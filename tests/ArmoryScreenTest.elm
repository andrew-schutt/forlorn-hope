module ArmoryScreenTest exposing (suite)

{-| The armory as the player meets it: earning renown, opening the armory,
training a unit, and fighting with it.
-}

import ArmoryScreen exposing (Msg(..))
import Dict
import Expect
import Game exposing (Game)
import Game.Armory exposing (Choice(..), Step(..))
import Game.Campaign as Campaign
import Game.Lane as Lane
import Game.Level as Level
import Game.Levels as Levels
import Game.Unit exposing (UnitKind(..))
import Html.Attributes
import Length
import LevelInPlay
import Main exposing (Effect(..), Msg(..), Screen(..))
import ProgramTest exposing (ProgramTest)
import Quantity
import Random
import Session exposing (Msg(..))
import Support.Fixtures exposing (first, second, threeLevels)
import Support.Progress exposing (saved)
import Telemetry exposing (Prop(..))
import Test exposing (Test)
import Test.Html.Query as Query
import Test.Html.Selector as Selector


suite : Test
suite =
    Test.describe "the armory"
        [ opening, choosing, onTheLevel, saving, telling ]


opening : Test
opening =
    Test.describe "getting there"
        [ Test.test "before anything is won there is no renown and no armory button" <|
            \_ ->
                page (Main.startCampaign threeLevels seed)
                    |> ProgramTest.expectViewHasNot [ Selector.class "armory-button" ]
        , Test.test "the list shows the renown left and earned, and the armory lists only the units met so far" <|
            \_ ->
                page (wonWithEveryGoal 1)
                    |> ProgramTest.clickButton "Armory (3 of 3 renown left)"
                    |> ProgramTest.expectView
                        (Expect.all
                            [ Query.has [ Selector.text "3 of 3 renown left to spend" ]
                            , Query.has [ Selector.text "More units join you further into the campaign." ]
                            , Query.findAll [ Selector.class "unit-card" ] >> Query.count (Expect.equal 2)
                            ]
                        )
        , Test.test "Back to levels returns to the list" <|
            \_ ->
                page (wonWithEveryGoal 1)
                    |> ProgramTest.clickButton "Armory (3 of 3 renown left)"
                    |> ProgramTest.clickButton "Back to levels"
                    |> ProgramTest.expectViewHas [ Selector.text "Choose a level" ]
        , Test.test "a won level's card marks how much of its renown is paid" <|
            \_ ->
                page (won 1 { budgetLeft = 0, survivors = 3 })
                    |> ProgramTest.expectViewHas [ Selector.class "level-renown", Selector.text "◆◆◇", Selector.attribute (Html.Attributes.attribute "aria-label" "2 of 3 renown") ]
        , Test.test "a won level with only its budget goal reached is marked 2 of 3, not 3" <|
            \_ ->
                page (won 1 { budgetLeft = 1000, survivors = 0 })
                    |> ProgramTest.expectViewHas [ Selector.class "level-renown", Selector.text "◆◆◇" ]
        , Test.test "the list marks the armory as worth a visit only when a step can be paid for" <|
            \_ ->
                [ won 1 { budgetLeft = 0, survivors = 0 }, wonWithEveryGoal 1 ]
                    |> List.map (Main.view >> Query.fromHtml >> Query.findAll [ Selector.class "worth-a-visit" ])
                    |> List.map2 (\expected found -> Query.count (Expect.equal expected) found) [ 0, 1 ]
                    |> (\expectations -> Expect.all (List.map always expectations) ())
        , Test.test "between waves the armory can't be opened: it would drop the game" <|
            \_ ->
                let
                    betweenWaves : Main.Model
                    betweenWaves =
                        Main.startCampaign [ Levels.reinforcements ] seed
                            |> updates [ ChooseLevel Levels.reinforcements ]
                            |> withGame (Game.init Levels.reinforcements seed |> Game.startAssault |> Game.steps 1)
                in
                ( game betweenWaves |> Maybe.map Game.status, updates [ OpenArmory ] betweenWaves |> inArmory )
                    |> Expect.equal ( Just Game.BetweenWaves, False )
        , Test.test "a victory says what the level has paid and what there is to spend, even too little for a step" <|
            \_ ->
                Main.startCampaign threeLevels seed
                    |> updates [ ChooseLevel first ]
                    |> withGame (nearlyWon first)
                    |> updates [ FrameElapsed 50 ]
                    |> page
                    |> ProgramTest.expectViewHas [ Selector.text "This level has paid 1 of its 3 renown. You have 1 to spend in the armory." ]
        , Test.test "a visit to the armory keeps the random state the next level starts from" <|
            \_ ->
                let
                    model : Main.Model
                    model =
                        won 1 { budgetLeft = 0, survivors = 0 }

                    seedOnSecond : Main.Model -> Maybe Random.Seed
                    seedOnSecond before =
                        case (updates [ ChooseLevel second ] before).screen of
                            Playing session ->
                                Just (Game.seed (Session.game session))

                            ChoosingLevel _ ->
                                Nothing

                            InArmory _ ->
                                Nothing
                in
                [ model, updates [ OpenArmory, ReturnToLevelSelect ] model ]
                    |> List.map seedOnSecond
                    |> Expect.equal [ Just seed, Just seed ]
        , Test.test "after a victory that pays for a step, the panel leads to the armory; mid-assault it can't be opened" <|
            \_ ->
                let
                    beforeTheEnd : Main.Model
                    beforeTheEnd =
                        won 2 { budgetLeft = 0, survivors = 0 }
                            |> updates [ ChooseLevel second ]
                            |> withGame (nearlyWon second)
                in
                Expect.all
                    [ \_ ->
                        updates [ OpenArmory ] beforeTheEnd
                            |> inArmory
                            |> Expect.equal False
                    , \_ ->
                        page (updates [ FrameElapsed 50 ] beforeTheEnd)
                            |> ProgramTest.expectViewHasNot [ Selector.text "renown)" ]
                    , \_ ->
                        won 1 { budgetLeft = 0, survivors = 3 }
                            |> updates [ ChooseLevel second ]
                            |> withGame (nearlyWon second)
                            |> updates [ FrameElapsed 50 ]
                            |> page
                            |> ProgramTest.clickButton "Armory (3 renown)"
                            |> ProgramTest.expectViewHas [ Selector.text "3 of 3 renown left to spend" ]
                    ]
                    ()
        ]


choosing : Test
choosing =
    Test.describe "choosing upgrades"
        [ Test.test "choosing one spends its renown, presses its button and changes the unit's numbers" <|
            \_ ->
                armoryWith 1
                    |> ProgramTest.clickButton "Padded coats"
                    |> ProgramTest.expectView
                        (Expect.all
                            [ Query.has [ Selector.text "0 of 3 renown left to spend" ]
                            , Query.has [ Selector.text "40 HP, speed 1.6" ]
                            , button "Padded coats" >> Query.has [ Selector.attribute (Html.Attributes.attribute "aria-pressed" "true") ]
                            ]
                        )
        , Test.test "with nothing left, the step's other choice can still be swapped to, but no other step can be bought" <|
            \_ ->
                armoryWith 1
                    |> ProgramTest.clickButton "Padded coats"
                    |> ProgramTest.expectView
                        (Expect.all
                            [ button "Light packs" >> Query.has [ Selector.disabled False ]
                            , button "Iron head" >> Query.has [ Selector.disabled True ]
                            , button "Sharp swords" >> Query.has [ Selector.disabled True ]
                            ]
                        )
        , Test.test "swapping keeps the price" <|
            \_ ->
                armoryWith 1
                    |> ProgramTest.clickButton "Padded coats"
                    |> ProgramTest.clickButton "Light packs"
                    |> ProgramTest.expectViewHas [ Selector.text "0 of 3 renown left to spend", Selector.text "30 HP, speed 1.9" ]
        , Test.test "the second step waits for the first even with renown to spare" <|
            \_ ->
                armoryWith 3
                    |> ProgramTest.expectView (button "Sharp swords" >> Query.has [ Selector.disabled True ])
        , Test.test "giving a step up returns its renown" <|
            \_ ->
                armoryWith 1
                    |> ProgramTest.clickButton "Padded coats"
                    |> ProgramTest.clickButton "Give up"
                    |> ProgramTest.expectViewHas [ Selector.text "3 of 3 renown left to spend", Selector.text "30 HP, speed 1.6" ]
        , Test.test "with both steps taken, the first step's button says it gives up both; the second's doesn't" <|
            \_ ->
                armoryWith 3
                    |> ProgramTest.clickButton "Padded coats"
                    |> ProgramTest.clickButton "Sharp swords"
                    |> ProgramTest.expectView
                        (Query.findAll [ Selector.class "give-up" ]
                            >> Expect.all
                                [ Query.index 0 >> Query.has [ Selector.exactText "Give up both", Selector.attribute (Html.Attributes.attribute "aria-label" "Give up both of Footman's steps") ]
                                , Query.index 1 >> Query.has [ Selector.exactText "Give up" ]
                                ]
                        )
        ]


onTheLevel : Test
onTheLevel =
    Test.describe "on the level"
        [ Test.test "a trained unit is deployed with its training, from the list and by Next level" <|
            \_ ->
                let
                    trained : Main.Model
                    trained =
                        wonWithEveryGoal 1 |> updates [ OpenArmory, InArmoryDo (Train Footman First Former), ReturnToLevelSelect ]

                    footmanHp : Main.Model -> Maybe Int
                    footmanHp model =
                        game model |> Maybe.map (Game.unitStats Footman >> .maxHp)
                in
                [ trained |> updates [ ChooseLevel first ]
                , trained
                    |> updates [ ChooseLevel first ]
                    |> withGame (nearlyWon first)
                    |> updates [ FrameElapsed 50, ChooseLevel second ]
                ]
                    |> List.map footmanHp
                    |> Expect.equal [ Just 40, Just 40 ]
        , Test.test "the panel shows the selected unit's trained numbers" <|
            \_ ->
                wonWithEveryGoal 1
                    |> updates [ OpenArmory, InArmoryDo (Train Footman First Former), ReturnToLevelSelect, ChooseLevel first ]
                    |> page
                    |> ProgramTest.expectViewHas [ Selector.text "40 HP, speed 1.6" ]
        , Test.test "the panel names the selected unit's training, which its numbers may not show" <|
            \_ ->
                wonWithEveryGoal 1
                    |> updates [ OpenArmory, InArmoryDo (Train Ram First Former), ReturnToLevelSelect, ChooseLevel first, OnLevel (SelectUnitType Ram) ]
                    |> page
                    |> ProgramTest.expectViewHas [ Selector.text "Trained: Iron head." ]
        , Test.test "the panel says what the level pays renown for, and marks what is already earned with the list's diamonds" <|
            \_ ->
                won 1 { budgetLeft = 20, survivors = 0 }
                    |> updates [ ChooseLevel first ]
                    |> page
                    |> ProgramTest.expectView
                        (Query.find [ Selector.class "goals" ]
                            >> Query.has [ Selector.text "◆ winning", Selector.text "◆ 20 budget left", Selector.text "◇ 3 survivors" ]
                        )
        ]


saving : Test
saving =
    Test.describe "saving"
        [ Test.test "training is saved at once; a click that changes nothing isn't" <|
            \_ ->
                let
                    armory : Main.Model
                    armory =
                        wonWithEveryGoal 1 |> updates [ OpenArmory ]

                    trained : Main.Model
                    trained =
                        updates [ InArmoryDo (Train Footman First Former) ] armory
                in
                ( Main.updateWithEffect (InArmoryDo (Train Footman First Former)) armory |> Tuple.second
                , Main.updateWithEffect (InArmoryDo (Train Footman First Former)) trained |> Tuple.second
                )
                    |> Expect.equal ( SaveProgress (Campaign.progress trained.campaign), NoEffect )
        ]


telling : Test
telling =
    Test.describe "what the game tells Rastro"
        [ Test.test "opening the armory, choosing and giving up; what changes nothing sends nothing" <|
            \_ ->
                wonWithEveryGoal 1
                    |> sentAll
                        [ OpenArmory
                        , InArmoryDo (Train Footman First Latter)
                        , InArmoryDo (Train Ram First Former)
                        , InArmoryDo (GiveUp Footman First)
                        , InArmoryDo (GiveUp Footman First)
                        ]
                    |> Expect.equal
                        [ { name = "armory.opened", props = [ ( "renown_left", Whole 3 ) ] }
                        , { name = "upgrade.chosen", props = [ ( "unit", Text "Footman" ), ( "upgrade", Text "Light packs" ), ( "renown_left", Whole 0 ) ] }
                        , { name = "upgrade.given_up", props = [ ( "unit", Text "Footman" ), ( "step", Whole 1 ), ( "renown_left", Whole 3 ) ] }
                        ]
        , Test.test "opening it from a finished level leaves the level first" <|
            \_ ->
                wonWithEveryGoal 1
                    |> updates [ ChooseLevel first ]
                    |> withGame (nearlyWon first)
                    |> updates [ FrameElapsed 50 ]
                    |> sentAll [ OpenArmory ]
                    |> List.map .name
                    |> Expect.equal [ "level.left", "armory.opened" ]
        ]



-- HELPERS


type alias Program =
    ProgramTest Main.Model Main.Msg (Cmd Main.Msg)


page : Main.Model -> Program
page model =
    ProgramTest.createElement
        { init = \_ -> ( model, Cmd.none )
        , update = Main.update
        , view = Main.view
        }
        |> ProgramTest.start ()


button : String -> Query.Single msg -> Query.Single msg
button name =
    Query.find [ Selector.tag "button", Selector.containing [ Selector.text name ] ]


seed : Random.Seed
seed =
    Random.initialSeed 2026


{-| The three-level campaign with this many levels won, each with this
result. The fixture levels' goals are 20 budget left and 3 survivors.
-}
won : Int -> Campaign.Best -> Main.Model
won count result =
    let
        fresh : Main.Model
        fresh =
            Main.startCampaign threeLevels seed

        names : List String
        names =
            List.map Level.name (List.take count threeLevels)
    in
    { fresh | campaign = Campaign.restore (saved names (Dict.fromList (List.map (\name -> ( name, result )) names))) fresh.campaign }


wonWithEveryGoal : Int -> Main.Model
wonWithEveryGoal count =
    won count { budgetLeft = 20, survivors = 3 }


armoryWith : Int -> Program
armoryWith count =
    wonWithEveryGoal count |> updates [ OpenArmory ] |> page


updates : List Main.Msg -> Main.Model -> Main.Model
updates msgs model =
    List.foldl (\msg current -> Main.update msg current |> Tuple.first) model msgs


sentAll : List Main.Msg -> Main.Model -> List Telemetry.Event
sentAll msgs model =
    List.foldl
        (\msg ( current, events ) ->
            let
                next : Main.Model
                next =
                    updates [ msg ] current
            in
            ( next, events ++ Main.telemetry msg current next )
        )
        ( model, [] )
        msgs
        |> Tuple.second


inArmory : Main.Model -> Bool
inArmory model =
    case model.screen of
        InArmory _ ->
            True

        ChoosingLevel _ ->
            False

        Playing _ ->
            False


game : Main.Model -> Maybe Game
game model =
    case model.screen of
        Playing session ->
            Just (Session.game session)

        ChoosingLevel _ ->
            Nothing

        InArmory _ ->
            Nothing


withGame : Game -> Main.Model -> Main.Model
withGame given model =
    case model.screen of
        Playing session ->
            { model | screen = Playing { session | play = LevelInPlay.mapGame (always given) session.play } }

        ChoosingLevel _ ->
            model

        InArmory _ ->
            model


{-| One footman a step from the keep, which has 1 HP left.
-}
nearlyWon : Level.Level -> Game
nearlyWon level =
    Game.assaultUnderWay
        { level = level
        , seed = seed
        , budget = 0
        , keepHp = 1
        , units =
            List.take 1 (Level.lanes level)
                |> List.map (\lane -> { kind = Footman, lane = lane, progress = Lane.length lane |> Quantity.minus (Length.meters 0.01), hp = 1 })
        , waiting = []
        , shots = []
        }
