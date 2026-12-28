module HoldHudTest exposing (suite)

{-| Hold and Charge in the panel (Phase 12, part two): every road's own
buttons, what the queue and the status line say of held units, and what
the page's telemetry hears.
-}

import Expect
import Game.Lane as Lane exposing (Lane)
import Game.Level as Level
import Game.Levels as Levels
import Game.Unit exposing (UnitKind(..))
import Html.Attributes
import Main exposing (Msg(..))
import Random
import Session exposing (Msg(..))
import Telemetry exposing (Event, Prop(..))
import Test exposing (Test)
import Test.Html.Query as Query
import Test.Html.Selector as Selector


suite : Test
suite =
    Test.describe "Hold and Charge in the panel"
        [ Test.test "every road starts open, with a Hold button and no Charge" <|
            \_ ->
                after []
                    |> Expect.all
                        [ button "Hold units at North" >> Query.has [ pressed "false" ]
                        , button "Hold units at South" >> Query.has [ pressed "false" ]
                        , hud >> Query.hasNot [ Selector.text "Charge (0)" ]
                        ]
        , Test.test "Hold is pressed while the road holds, its units show as held, and Charge waits for the assault" <|
            \_ ->
                after [ HoldEntry north, DeployToLane north, DeployToLane south ]
                    |> Expect.all
                        [ button "Hold units at North" >> Query.has [ pressed "true" ]
                        , button "Hold units at South" >> Query.has [ pressed "false" ]
                        , button "Charge from North" >> Query.has [ Selector.text "Charge (1)", Selector.disabled True ]
                        , queue >> Query.has [ Selector.text "1 × Footman → South" ]
                        , queue >> Query.has [ Selector.text "1 × Footman → North, held" ]
                        , hud >> Query.has [ Selector.text "2 ordered" ]
                        ]
        , Test.test "under way, the counts keep the held units apart, and Charge sends them in" <|
            \_ ->
                let
                    underWay : Main.Model
                    underWay =
                        after [ HoldEntry north, DeployToLane north, DeployToLane north, DeployToLane south, StartAssault ]
                            |> updates [ FrameElapsed 20 ]
                in
                Expect.all
                    [ \_ -> underWay |> hud |> Query.has [ Selector.text "1 on the field, 0 waiting to enter, 2 held" ]
                    , \_ -> underWay |> button "Charge from North" |> Query.has [ Selector.text "Charge (2)", Selector.disabled False ]
                    , \_ ->
                        underWay
                            |> updates [ OnLevel (ChargeEntry north), FrameElapsed 20 ]
                            |> hud
                            |> Query.has [ Selector.text "2 on the field, 1 waiting to enter" ]
                    ]
                    ()
        , Test.test "with only held units left, the status line says they wait for the order" <|
            \_ ->
                after [ HoldEntry north, DeployToLane north, StartAssault ]
                    |> updates [ FrameElapsed 20 ]
                    |> hud
                    |> Query.find [ Selector.class "status" ]
                    |> Query.has [ Selector.text "Your units are holding. Charge when you are ready." ]
        , Test.test "pressing Hold again opens the road" <|
            \_ ->
                after [ HoldEntry north, DeployToLane north, OpenEntry north ]
                    |> Expect.all
                        [ button "Hold units at North" >> Query.has [ pressed "false" ]
                        , queue >> Query.has [ Selector.text "1 × Footman → North" ]
                        ]
        , Test.test "each of the three reports what it did, and nothing when it did nothing" <|
            \_ ->
                [ telemetryOf [] (HoldEntry north)
                , telemetryOf [ HoldEntry north ] (HoldEntry north)
                , telemetryOf [ HoldEntry north, DeployToLane north ] (OpenEntry north)
                , telemetryOf [] (OpenEntry north)
                , telemetryOf [ HoldEntry north, DeployToLane north, StartAssault ] (ChargeEntry north)
                , telemetryOf [ HoldEntry north, DeployToLane north ] (ChargeEntry north)
                ]
                    |> Expect.equal
                        [ [ event "entry.held" [] ]
                        , []
                        , [ event "entry.opened" [] ]
                        , []
                        , [ event "entry.charged" [ ( "units", Whole 1 ) ] ]
                        , []
                        ]
        , Test.test "on a level with one road the queue marks held units without naming it" <|
            \_ ->
                startOn Levels.approach
                    |> updates [ OnLevel (HoldEntry (Level.firstLane Levels.approach)), OnLevel (DeployToLane (Level.firstLane Levels.approach)) ]
                    |> queue
                    |> Query.has [ Selector.text "1 × Footman, held" ]
        ]



-- HELPERS


startOn : Level.Level -> Main.Model
startOn level =
    Main.startCampaign [ level ] (Random.initialSeed 1) |> updates [ ChooseLevel level ]


after : List Session.Msg -> Main.Model
after msgs =
    startOn Levels.twoRoads |> updates (List.map OnLevel (SelectUnitType Footman :: msgs))


updates : List Main.Msg -> Main.Model -> Main.Model
updates msgs model =
    List.foldl (\msg current -> Tuple.first (Main.updateWithEffect msg current)) model msgs


telemetryOf : List Session.Msg -> Session.Msg -> List Event
telemetryOf before msg =
    let
        model : Main.Model
        model =
            after before
    in
    Main.telemetry (OnLevel msg) model (updates [ OnLevel msg ] model)


event : String -> List ( String, Prop ) -> Event
event name more =
    Event name ([ ( "level", Text "Two Roads" ), ( "lane", Text "North" ) ] ++ more)


hud : Main.Model -> Query.Single Main.Msg
hud model =
    Main.view model |> Query.fromHtml |> Query.find [ Selector.class "hud" ]


queue : Main.Model -> Query.Single Main.Msg
queue =
    hud >> Query.find [ Selector.class "queue" ]


button : String -> Main.Model -> Query.Single Main.Msg
button label =
    hud >> Query.find [ Selector.tag "button", Selector.attribute (Html.Attributes.attribute "aria-label" label) ]


pressed : String -> Selector.Selector
pressed value =
    Selector.attribute (Html.Attributes.attribute "aria-pressed" value)


north : Lane
north =
    Level.firstLane Levels.twoRoads


south : Lane
south =
    Level.lanes Levels.twoRoads |> List.filter (\lane -> Lane.name lane == "South") |> List.head |> Maybe.withDefault north
