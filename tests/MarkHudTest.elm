module MarkHudTest exposing (suite)

{-| Choosing the sappers' target in the page: by clicking a tower, or with
the panel's button.
-}

import BoardView
import Expect
import Game
import Game.Board exposing (Tile)
import Game.Levels as Levels
import Html.Attributes
import Main exposing (Msg(..), Screen(..))
import Random
import Session exposing (Msg(..), Session)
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
                onLevel (\session -> [ BoardView.boardClick session first, BoardView.boardClick session { column = 5, row = 4 } |> Maybe.map (always (MarkTower first)) ])
                    |> Expect.equal [ Just (MarkTower first), Just (MarkTower first) ]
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
        , Test.test "it names the tower and its place among them" <|
            \_ ->
                playing |> press 1 |> hud |> Query.find [ Selector.class "sapper-target" ] |> Query.find [ Selector.tag "button" ] |> Query.has [ Selector.text "Archer tower 1", Selector.attribute (Html.Attributes.attribute "aria-label" ("Sappers attack: Archer tower (1 of " ++ String.fromInt count ++ "). Choose the next tower")) ]
        , Test.test "pointing at a tower says a click sends the sappers for it" <|
            \_ ->
                playing
                    |> updates [ OnLevel (PointAtTile (Just first)) ]
                    |> hud
                    |> Query.find [ Selector.class "hover-info" ]
                    |> Query.has [ Selector.containing [ Selector.text "Click to send your sappers for it." ] ]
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
        |> Maybe.map .tile
        |> Maybe.withDefault { column = -1, row = -1 }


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
