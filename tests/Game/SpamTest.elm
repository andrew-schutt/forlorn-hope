module Game.SpamTest exposing (suite)

{-| No level falls to the simplest strategy there is: buy as many rams as
the budget and the level's limit allow and send them all down one lane
(or split them across the lanes). The owner found that after Phase 4 a
whole budget of rams won every level that offers rams but Heavy Bolts;
levels then capped rams (see DECISIONS, "Ram spam and unit limits"). Since
the ram became a gate breaker (Phase 11), only Kill Zone and Boiling Oil
still need a cap.
-}

import Expect
import Game exposing (Outcome(..), Status(..))
import Game.Armory exposing (Choice(..), Training(..))
import Game.Lane as Lane
import Game.Level as Level exposing (Level)
import Game.Levels as Levels
import Game.Unit as Unit exposing (UnitKind(..))
import Random
import Support.Armory exposing (everyTraining, trainedIn)
import Support.Siege as Siege exposing (Army)
import Test exposing (Test)


suite : Test
suite =
    Test.describe "as many rams as the level allows, and nothing else,"
        [ Test.test "some levels offer rams, so these tests check something" <|
            \_ ->
                List.length ramLevels
                    |> Expect.atLeast 5
        , Test.describe "wins on none of 20 seeds, down any lane or split"
            (List.map
                (\level ->
                    Test.test (Level.name level) <|
                        \_ ->
                            ramArmies level
                                |> List.map (\( name, army ) -> ( name, Siege.winsOver (List.range 1 20) level army ))
                                |> List.filter (\( _, wins ) -> wins > 0)
                                |> Expect.equal []
                )
                ramLevels
            )
        , Test.describe "wins on none of 5 seeds however the rams are trained, down any lane or split"
            (List.map
                (\level ->
                    Test.test (Level.name level) <|
                        \_ ->
                            List.map2 Tuple.pair (List.range 1 (List.length everyTraining)) everyTraining
                                |> List.concatMap
                                    (\( way, training ) ->
                                        ramArmies level
                                            |> List.map (\( name, army ) -> ( way, name, trainedWins training level army ))
                                    )
                                |> List.filter (\( _, _, wins ) -> wins > 0)
                                |> Expect.equal []
                )
                ramLevels
            )
        , Test.describe "from Tar Road on, no kind wins alone on any of 5 seeds (3 with two waves), fully trained any way: as many as the level allows, in every wave, down any road each time"
            (List.map
                (\level ->
                    Test.test (Level.name level) <|
                        \_ ->
                            Level.units level
                                |> List.concatMap (\kind -> List.concatMap (\training -> List.map (\roads -> ( kind, training, roads )) (roadsPerWave level)) bothSteps)
                                |> List.filter (\( kind, training, roads ) -> winsAlone level kind training roads)
                                |> Expect.equal []
                )
                fromTarRoad
            )
        , Test.test "those are the last 12 levels" <|
            \_ ->
                ( List.head fromTarRoad |> Maybe.map Level.name, List.length fromTarRoad )
                    |> Expect.equal ( Just "Tar Road", 12 )
        , Test.test "every unit limit from Tar Road on is needed: without the level's limits, an army it forbids wins on some of 20 seeds, and with them on none" <|
            \_ ->
                forbidden
                    |> List.map (\army -> ( ( Level.name army.level, army.limited ), winsForbidden (withoutLimits army.level) army > 0, winsForbidden army.level army ))
                    |> Expect.equal (List.map (\army -> ( ( Level.name army.level, army.limited ), True, 0 )) forbidden)
        , Test.test "each of those limits has its army" <|
            \_ ->
                fromTarRoad
                    |> List.concatMap (\level -> List.filter (\kind -> Level.unitLimit kind level /= Nothing) Unit.all |> List.map (\kind -> ( Level.name level, kind )))
                    |> Expect.equal (List.map (\army -> ( Level.name army.level, army.limited )) forbidden)
        , Test.test "Kill Zone and Boiling Oil still need their ram limit: without it, rams alone win on some of 20 seeds, and no other level limits rams" <|
            \_ ->
                let
                    spamWins : Level -> Bool
                    spamWins level =
                        ramArmies level |> List.any (\( _, army ) -> Siege.winsOver (List.range 1 20) level army > 0)
                in
                Levels.all
                    |> List.filter (\level -> Level.unitLimit Ram level /= Nothing)
                    |> List.map (\level -> ( Level.name level, spamWins (withoutRamLimit level) ))
                    |> Expect.equal [ ( "Kill Zone", True ), ( "Boiling Oil", True ) ]
        ]


{-| An army that a level's limit on one kind forbids: that kind alone, or with
footmen, trained so, down these roads (one for each wave).
-}
type alias Forbidden =
    { level : Level
    , limited : UnitKind
    , training : Training
    , waves : List ( List ( Int, UnitKind ), String )
    }


{-| One for each limit from Tar Road on, in the order of the levels and of
`Unit.all`.
-}
forbidden : List Forbidden
forbidden =
    [ Forbidden Levels.tarRoad Footman (TwoSteps Former Former) [ ( [ ( 20, Footman ) ], "Road" ) ]
    , Forbidden Levels.tarRoad Scout (TwoSteps Former Former) [ ( [ ( 40, Scout ) ], "Road" ) ]
    , Forbidden Levels.tarRoad Catapult Untrained [ ( [ ( 4, Catapult ), ( 2, Footman ) ], "Road" ) ]
    , Forbidden Levels.lookout Footman (TwoSteps Former Former) [ ( [ ( 20, Footman ) ], "Road" ) ]
    , Forbidden Levels.lookout Shieldbearer (TwoSteps Former Latter) [ ( [ ( 10, Shieldbearer ) ], "Road" ) ]
    , Forbidden Levels.lookout Catapult Untrained [ ( [ ( 4, Catapult ), ( 2, Footman ) ], "Road" ) ]
    , Forbidden Levels.gauntlet Shieldbearer (TwoSteps Former Latter) [ ( [ ( 12, Shieldbearer ) ], "Road" ) ]
    , Forbidden Levels.reinforcements Catapult (TwoSteps Former Former) [ ( [ ( 3, Catapult ) ], "Road" ), ( [ ( 3, Catapult ) ], "Road" ) ]
    , Forbidden Levels.downTheBarrel Footman (TwoSteps Former Former) [ ( [ ( 25, Footman ) ], "Road" ) ]
    , Forbidden Levels.downTheBarrel Shieldbearer (TwoSteps Former Latter) [ ( [ ( 12, Shieldbearer ) ], "Road" ) ]
    , Forbidden Levels.fallingFire Shieldbearer (TwoSteps Former Former) [ ( [ ( 13, Shieldbearer ) ], "Gated" ) ]
    , Forbidden Levels.fallingFire Catapult Untrained [ ( [ ( 6, Catapult ) ], "Gated" ) ]
    , Forbidden Levels.marksman Footman (OneStep Former) [ ( [ ( 28, Footman ) ], "Road" ) ]
    , Forbidden Levels.marksman Scout (OneStep Former) [ ( [ ( 56, Scout ) ], "Road" ) ]
    , Forbidden Levels.marksman Shieldbearer (OneStep Former) [ ( [ ( 14, Shieldbearer ) ], "Road" ) ]
    , Forbidden Levels.marksman Catapult Untrained [ ( [ ( 6, Catapult ) ], "Road" ) ]
    , Forbidden Levels.crossroads Catapult (TwoSteps Latter Latter) [ ( [ ( 6, Catapult ) ], "West" ) ]
    , Forbidden Levels.theReserve Footman Untrained [ ( [ ( 17, Footman ) ], "East" ), ( [ ( 30, Footman ) ], "West" ) ]
    , Forbidden Levels.theReserve Scout (TwoSteps Former Former) [ ( [ ( 34, Scout ) ], "East" ), ( [ ( 60, Scout ) ], "West" ) ]
    , Forbidden Levels.theReserve Priest Untrained [ ( [ ( 3, Sapper ), ( 9, Footman ) ], "East" ), ( [ ( 6, Priest ), ( 12, Footman ) ], "West" ) ]
    , Forbidden Levels.watch Catapult Untrained [ ( [ ( 4, Catapult ), ( 10, Footman ) ], "South" ) ]
    , Forbidden Levels.lastKeep Catapult (TwoSteps Former Former) [ ( [ ( 4, Catapult ) ], "East" ), ( [ ( 4, Catapult ), ( 16, Footman ) ], "East" ) ]
    ]


winsForbidden : Level -> Forbidden -> Int
winsForbidden level army =
    let
        waves : List Army
        waves =
            List.map (\( force, road ) -> List.concatMap (\( count, kind ) -> List.repeat count ( kind, road )) force) army.waves
    in
    List.range 1 20
        |> List.filter (\seed -> Game.status (Siege.playOutTrained (trainedIn army.limited army.training) level waves (Random.initialSeed seed)) == Over Victory)
        |> List.length


{-| The level with no limits (itself if that were rejected, so the test that
uses it would fail).
-}
withoutLimits : Level -> Level
withoutLimits given =
    let
        shipped : Level.Definition
        shipped =
            Level.definition given
    in
    Level.fromDefinition { shipped | unitLimits = Level.noLimits }
        |> Result.withDefault given


fromTarRoad : List Level
fromTarRoad =
    List.drop 11 Levels.all


{-| Every way to take both steps. Each does all that its first step alone does.
-}
bothSteps : List Training
bothSteps =
    List.filter
        (\training ->
            case training of
                Untrained ->
                    False

                OneStep _ ->
                    False

                TwoSteps _ _ ->
                    True
        )
        everyTraining


{-| Every choice of a road for each wave.
-}
roadsPerWave : Level -> List (List String)
roadsPerWave level =
    let
        roads : List String
        roads =
            List.map Lane.name (Level.lanes level)
    in
    List.foldl
        (\_ chosen -> List.concatMap (\road -> List.map ((::) road) chosen) roads)
        (List.map List.singleton roads)
        (Level.waves level)


{-| Whether one kind alone, trained so, wins on any seed. Orders that the
money or the level's limit doesn't cover are refused when played.
-}
winsAlone : Level -> UnitKind -> Training -> List String -> Bool
winsAlone level kind training roads =
    let
        most : Int
        most =
            (Level.budget level + List.sum (List.map .budget (Level.waves level))) // (Unit.stats kind).cost

        tries : Int
        tries =
            if List.isEmpty (Level.waves level) then
                5

            else
                3
    in
    List.range 1 tries
        |> List.any
            (\seed ->
                (Siege.playOutTrained (trainedIn kind training) level (List.map (\road -> List.repeat most ( kind, road )) roads) (Random.initialSeed seed)
                    |> Game.status
                )
                    == Over Victory
            )


{-| On how many of 5 seeds this army wins with its rams trained so. A level
with later waves gets the same army again in each, as far as money goes.
-}
trainedWins : Training -> Level -> Army -> Int
trainedWins training level army =
    List.range 1 5
        |> List.filter
            (\seed ->
                (Siege.playOutTrained (trainedIn Ram training) level (List.repeat (1 + List.length (Level.waves level)) army) (Random.initialSeed seed)
                    |> Game.status
                )
                    == Over Victory
            )
        |> List.length


{-| The level with no limit on rams. If it were rejected this is the level
itself, on which rams alone don't win, so the test above would fail.
-}
withoutRamLimit : Level -> Level
withoutRamLimit given =
    let
        shipped : Level.Definition
        shipped =
            Level.definition given

        limits : Level.UnitLimits
        limits =
            shipped.unitLimits
    in
    Level.fromDefinition { shipped | unitLimits = { limits | ram = Nothing } }
        |> Result.withDefault given


ramLevels : List Level
ramLevels =
    List.filter (\level -> List.member Ram (Level.units level)) Levels.all


{-| As many rams as the budget buys (orders past the level's limit are
refused when played): all down each lane in turn, and, if the level has
more than one lane, split evenly across them in turn.
-}
ramArmies : Level -> List ( String, Army )
ramArmies level =
    let
        count : Int
        count =
            Level.budget level // (Unit.stats Ram).cost

        names : List String
        names =
            List.map Lane.name (Level.lanes level)

        split : List ( String, Army )
        split =
            if List.length names > 1 then
                [ ( "split"
                  , List.range 0 (count - 1)
                        |> List.filterMap (\i -> List.head (List.drop (modBy (List.length names) i) names))
                        |> List.map (\lane -> ( Ram, lane ))
                  )
                ]

            else
                []
    in
    List.map (\lane -> ( lane, List.repeat count ( Ram, lane ) )) names ++ split
