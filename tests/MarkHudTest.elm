module MarkHudTest exposing (suite)

{-| Choosing the sappers' target in the page: by clicking a tower, or with
the panel's button.
-}

import BoardView
import Expect
import Game
import Game.Board exposing (Tile)
import Game.Lane as Lane
import Game.Level as Level exposing (Level)
import Game.Levels as Levels
import Game.Unit exposing (UnitKind(..))
import Html.Attributes
import Json.Encode as Encode
import Length
import Main exposing (Msg(..), Screen(..))
import Point2d
import Point3d
import Point3d.Projection
import Quantity
import Random
import Rectangle2d
import Render.Camera
import Render.Layout
import Render.Picking as Picking
import Session exposing (Msg(..), Session)
import Support.Fixtures as Fixtures
import Telemetry exposing (Event, Prop(..))
import Test exposing (Test)
import Test.Html.Event as Event
import Test.Html.Query as Query
import Test.Html.Selector as Selector


suite : Test
suite =
    Test.describe "choosing the sappers' target"
        [ Test.test "a click on a tower beside a road marks it; one on the road still sends a unit" <|
            \_ ->
                onLevel (\session -> [ BoardView.boardClick session first, BoardView.boardClick session onTheRoad ])
                    |> Expect.equal [ Just (MarkTower first), Just (DeployToLane (Level.firstLane Levels.sappersRoad)) ]
        , Test.test "a tap on it only describes it: looking gives no orders" <|
            \_ ->
                [ [ ( "pointerType", Encode.string "touch" ) ], [ ( "pointerType", Encode.string "mouse" ) ], [] ]
                    |> List.map clickFirst
                    |> Expect.equal [ Ok (OnLevel (PointAtTile (Just first))), Ok (OnLevel (MarkTower first)), Ok (OnLevel (MarkTower first)) ]
        , Test.test "marking a tower describes it too" <|
            \_ ->
                playing
                    |> updates [ OnLevel (MarkTower first) ]
                    |> hud
                    |> Query.find [ Selector.class "hover-info" ]
                    |> Query.has [ Selector.containing [ Selector.text "Your sappers go for it. The Sappers button chooses another." ] ]
        , Test.test "a tower no sapper can reach isn't marked by a click" <|
            \_ ->
                Main.startCampaign [ Levels.outOfReach ] (Random.initialSeed 1)
                    |> updates [ ChooseLevel Levels.outOfReach ]
                    |> hud
                    |> Query.hasNot [ Selector.text "Sappers:" ]
        , Test.test "the panel says who the sappers go for, and its button moves the mark along the towers and off again" <|
            \_ ->
                List.range 0 (count + 1)
                    |> List.map (\presses -> playing |> press presses |> markedTile)
                    |> (\marks ->
                            ( List.take 2 marks
                            , List.drop count marks |> List.map ((==) Nothing)
                            )
                       )
                    |> Expect.equal ( [ Nothing, Just first ], [ False, True ] )
        , Test.test "it names the tower, with its number along the road" <|
            \_ ->
                playing |> press 1 |> hud |> Query.find [ Selector.class "sapper-target" ] |> Query.find [ Selector.tag "button" ] |> Query.has [ Selector.text "Archer tower 1 ▸", Selector.attribute (Html.Attributes.attribute "aria-label" "Sappers attack: Archer tower 1. Choose the next tower") ]
        , Test.test "the only one of its kind has no number" <|
            \_ ->
                Main.startCampaign [ Levels.downTheBarrel ] (Random.initialSeed 1)
                    |> updates [ ChooseLevel Levels.downTheBarrel, OnLevel (MarkTower { column = 11, row = 6 }) ]
                    |> hud
                    |> Query.has [ Selector.text "Cannon ▸" ]
        , Test.test "pointing at a tower says a click sends the sappers for it" <|
            \_ ->
                playing
                    |> updates [ OnLevel (PointAtTile (Just first)) ]
                    |> hud
                    |> Query.find [ Selector.class "hover-info" ]
                    |> Query.has [ Selector.containing [ Selector.text "The Sappers button (or a mouse click here) sends your sappers for it." ] ]
        , Test.test "and at one no sapper can reach, that it is too far, but only on a level with sappers" <|
            \_ ->
                Fixtures.build withoutSappers <|
                    \noSappers ->
                        [ Levels.marksman, Levels.outOfReach, noSappers ]
                            |> List.map
                                (\level ->
                                    let
                                        says : List String -> Bool
                                        says texts =
                                            Main.startCampaign [ level ] (Random.initialSeed 1)
                                                |> updates [ ChooseLevel level, OnLevel (PointAtTile (outOfReachOn level)) ]
                                                |> hud
                                                |> Query.find [ Selector.class "hover-info" ]
                                                |> Query.has [ Selector.containing (List.map Selector.text texts) ]
                                                |> (==) Expect.pass
                                    in
                                    ( says [ "/100 HP): " ], says [ "Too far from the road for sappers." ] )
                                )
                            |> Expect.equal [ ( True, True ), ( True, True ), ( True, False ) ]
        , Test.test "once the game is over, pointing at the marked tower offers nothing" <|
            \_ ->
                Fixtures.build doomed <|
                    \level ->
                        Main.startCampaign [ level ] (Random.initialSeed 1)
                            |> updates
                                ([ ChooseLevel level, OnLevel (MarkTower first) ]
                                    ++ List.repeat 6 (OnLevel (DeployToLane (Level.firstLane level)))
                                    ++ [ OnLevel (PointAtTile (Just first)), OnLevel StartAssault ]
                                    ++ List.repeat 200 (FrameElapsed 250)
                                )
                            |> hud
                            |> Expect.all
                                [ Query.has [ Selector.containing [ Selector.text "Victory!" ] ]
                                , Query.find [ Selector.class "hover-info" ] >> Query.has [ Selector.containing [ Selector.text "Archer tower (" ] ]
                                , Query.hasNot [ Selector.containing [ Selector.text "Your sappers go for it" ] ]
                                ]
        , Test.test "marking and unmarking are reported" <|
            \_ ->
                let
                    marked : Main.Model
                    marked =
                        updates [ OnLevel (MarkTower first) ] playing
                in
                [ Main.telemetry (OnLevel (MarkTower first)) playing marked
                , Main.telemetry (OnLevel (MarkTower first)) marked (updates [ OnLevel (MarkTower first) ] marked)
                ]
                    |> Expect.equal
                        [ [ Event "tower.marked" [ ( "level", Text "Sappers' Road" ), ( "tower", Text "Archer tower" ) ] ]
                        , [ Event "tower.unmarked" [ ( "level", Text "Sappers' Road" ), ( "tower", Text "Archer tower" ) ] ]
                        ]
        ]


playing : Main.Model
playing =
    Main.startCampaign [ Levels.sappersRoad ] (Random.initialSeed 1) |> updates [ ChooseLevel Levels.sappersRoad ]


{-| How many towers sappers could attack there.
-}
count : Int
count =
    List.length (Game.markable (Game.init Levels.sappersRoad (Random.initialSeed 1)))


first : Tile
first =
    Game.markable (Game.init Levels.sappersRoad (Random.initialSeed 1))
        |> List.head
        |> Maybe.map (.tower >> .tile)
        |> Maybe.withDefault { column = -1, row = -1 }


onTheRoad : Tile
onTheRoad =
    Lane.tileAt (Level.firstLane Levels.sappersRoad) (Length.meters 4) |> Maybe.withDefault { column = -1, row = -1 }


{-| A tower on this level that stands beside no road.
-}
outOfReachOn : Level -> Maybe Tile
outOfReachOn level =
    Level.towers level
        |> List.map .tile
        |> List.filter (\tile -> List.all (\lane -> Lane.sapStop lane tile == Nothing) (Level.lanes level))
        |> List.head


{-| Out of Reach, offering footmen alone.
-}
withoutSappers : Level.Definition
withoutSappers =
    let
        base : Level.Definition
        base =
            Level.definition Levels.outOfReach
    in
    { base | units = [ Footman ] }


{-| Sappers' Road with one tower and a keep that falls to the first blow.
-}
doomed : Level.Definition
doomed =
    let
        base : Level.Definition
        base =
            Level.definition Levels.sappersRoad
    in
    { base | keepHp = 1, towers = List.filter (\site -> site.tile == first) base.towers }


{-| A click on the ground of the first tower's tile, with these fields in
the event besides where it was.
-}
clickFirst : List ( String, Encode.Value ) -> Result String Main.Msg
clickFirst fields =
    let
        viewport : Picking.Viewport
        viewport =
            Render.Layout.boardViewport playing.window

        at : { x : Float, y : Float }
        at =
            Point3d.meters (toFloat first.column + 0.5) (toFloat first.row + 0.5) 0.4
                |> Point3d.Projection.toScreenSpace
                    (Render.Camera.forLevel Levels.sappersRoad viewport)
                    (Rectangle2d.from (Point2d.xy Quantity.zero viewport.height) (Point2d.xy viewport.width Quantity.zero))
                |> Point2d.toPixels
    in
    Main.view playing
        |> Query.fromHtml
        |> Query.find [ Selector.class "board" ]
        |> Event.simulate (Event.custom "click" (Encode.object (( "offsetX", Encode.float at.x ) :: ( "offsetY", Encode.float at.y ) :: fields)))
        |> Event.toResult


press : Int -> Main.Model -> Main.Model
press times model =
    if times <= 0 then
        model

    else
        case
            hud model
                |> Query.find [ Selector.class "sapper-target" ]
                |> Query.find [ Selector.tag "button" ]
                |> Event.simulate Event.click
                |> Event.toResult
        of
            Ok msg ->
                press (times - 1) (updates [ msg ] model)

            Err _ ->
                model


markedTile : Main.Model -> Maybe Tile
markedTile model =
    case model.screen of
        Playing session ->
            Game.markedTower (Session.game session) |> Maybe.map .tile

        _ ->
            Nothing


onLevel : (Session -> List a) -> List a
onLevel read =
    case playing.screen of
        Playing session ->
            read session

        _ ->
            []


updates : List Main.Msg -> Main.Model -> Main.Model
updates msgs model =
    List.foldl (\msg current -> Tuple.first (Main.updateWithEffect msg current)) model msgs


hud : Main.Model -> Query.Single Main.Msg
hud model =
    Main.view model |> Query.fromHtml |> Query.find [ Selector.class "hud" ]
