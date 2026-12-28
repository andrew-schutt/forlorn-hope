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
import Game.Armory as Armory exposing (Choice(..), Training(..))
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
        , Test.describe "from Tar Road on, no kind wins alone on any of 5 seeds (3 with two waves), fully trained any way: as many as the level allows, down any road each time, spending all of the first wave's money, half of it, or just enough on 10 units to draw a reserve"
            (List.concatMap
                (\level ->
                    List.map
                        (\kind ->
                            Test.test (Level.name level ++ ", " ++ (Unit.stats kind).name) <|
                                \_ ->
                                    bothSteps
                                        |> List.concatMap (\training -> List.map (\roads -> ( training, roads )) (roadsPerWave level))
                                        |> List.filter (\( training, roads ) -> winsAlone level kind training roads)
                                        |> Expect.equal []
                        )
                        (Level.units level)
                )
                fromTarRoad
            )
        , Test.test "those are the last 12 levels" <|
            \_ ->
                ( List.head fromTarRoad |> Maybe.map Level.name, List.length fromTarRoad )
                    |> Expect.equal ( Just "Tar Road", 12 )
        , Test.describe "every unit limit from Tar Road on is needed: with the limit an army it forbids never wins, and without that one limit it wins 18 games of 20, or for footmen alone on three levels 30 of 200"
            (List.map
                (\army ->
                    Test.test (Level.name army.level ++ ", " ++ (Unit.stats army.limited).name) <|
                        \_ ->
                            ( winsForbidden (withoutLimit army.limited army.level) army >= army.without.atLeast, winsForbidden army.level army )
                                |> Expect.equal ( True, 0 )
                )
                forbidden
            )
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


{-| An army that a level's limit on one kind forbids: too many of that kind,
alone or with a few others, trained so, down these roads (one for each wave).
`without` says in how many games it is played, and in how many of them it must
win once that limit is lifted. Footmen alone on Tar Road, The Lookout and Down
the Barrel are no sure thing even then (46, 81 and 42 wins of 200), so they get
ten times the games: enough to tell them from an army that never wins.
-}
type alias Forbidden =
    { level : Level
    , limited : UnitKind
    , trained : List ( UnitKind, Training )
    , without : { games : Int, atLeast : Int }
    , waves : List ( List ( Int, UnitKind ), String )
    }


{-| One for each limit from Tar Road on, in the order of the levels and of
`Unit.all`.
-}
forbidden : List Forbidden
forbidden =
    [ Forbidden Levels.tarRoad Footman [ ( Footman, TwoSteps Former Former ) ] { games = 200, atLeast = 30 } [ ( [ ( 20, Footman ) ], "Road" ) ]
    , Forbidden Levels.tarRoad Scout [ ( Scout, TwoSteps Former Former ) ] { games = 20, atLeast = 18 } [ ( [ ( 1, Footman ), ( 38, Scout ) ], "Road" ) ]
    , Forbidden Levels.tarRoad Catapult [] { games = 20, atLeast = 18 } [ ( [ ( 4, Catapult ), ( 2, Footman ) ], "Road" ) ]
    , Forbidden Levels.lookout Footman [ ( Footman, TwoSteps Former Former ) ] { games = 200, atLeast = 30 } [ ( [ ( 20, Footman ) ], "Road" ) ]
    , Forbidden Levels.lookout Shieldbearer [ ( Shieldbearer, TwoSteps Former Latter ) ] { games = 20, atLeast = 18 } [ ( [ ( 10, Shieldbearer ) ], "Road" ) ]
    , Forbidden Levels.lookout Catapult [] { games = 20, atLeast = 18 } [ ( [ ( 4, Catapult ), ( 2, Footman ) ], "Road" ) ]
    , Forbidden Levels.gauntlet Shieldbearer [ ( Shieldbearer, TwoSteps Former Latter ) ] { games = 20, atLeast = 18 } [ ( [ ( 12, Shieldbearer ) ], "Road" ) ]
    , Forbidden Levels.reinforcements Catapult [ ( Catapult, TwoSteps Former Former ) ] { games = 20, atLeast = 18 } [ ( [ ( 3, Catapult ) ], "Road" ), ( [ ( 3, Catapult ) ], "Road" ) ]
    , Forbidden Levels.downTheBarrel Footman [ ( Footman, TwoSteps Former Former ) ] { games = 200, atLeast = 30 } [ ( [ ( 25, Footman ) ], "Road" ) ]
    , Forbidden Levels.downTheBarrel Shieldbearer [ ( Shieldbearer, TwoSteps Former Latter ) ] { games = 20, atLeast = 18 } [ ( [ ( 12, Shieldbearer ) ], "Road" ) ]
    , Forbidden Levels.fallingFire Shieldbearer [ ( Shieldbearer, TwoSteps Former Former ) ] { games = 20, atLeast = 18 } [ ( [ ( 13, Shieldbearer ) ], "Gated" ) ]
    , Forbidden Levels.fallingFire Catapult [] { games = 20, atLeast = 18 } [ ( [ ( 6, Catapult ) ], "Gated" ) ]
    , Forbidden Levels.marksman Footman [ ( Footman, OneStep Former ) ] { games = 20, atLeast = 18 } [ ( [ ( 28, Footman ) ], "Road" ) ]
    , Forbidden Levels.marksman Scout [ ( Scout, OneStep Former ) ] { games = 20, atLeast = 18 } [ ( [ ( 56, Scout ) ], "Road" ) ]
    , Forbidden Levels.marksman Shieldbearer [ ( Shieldbearer, OneStep Former ) ] { games = 20, atLeast = 18 } [ ( [ ( 14, Shieldbearer ) ], "Road" ) ]
    , Forbidden Levels.marksman Catapult [] { games = 20, atLeast = 18 } [ ( [ ( 6, Catapult ) ], "Road" ) ]
    , Forbidden Levels.crossroads Catapult [ ( Catapult, TwoSteps Latter Latter ) ] { games = 20, atLeast = 18 } [ ( [ ( 6, Catapult ) ], "West" ) ]
    , Forbidden Levels.theReserve Footman [] { games = 20, atLeast = 18 } [ ( [ ( 17, Footman ) ], "East" ), ( [ ( 30, Footman ) ], "West" ) ]
    , Forbidden Levels.theReserve Scout [ ( Scout, TwoSteps Former Former ) ] { games = 20, atLeast = 18 } [ ( [ ( 34, Scout ) ], "East" ), ( [ ( 60, Scout ) ], "West" ) ]
    , Forbidden Levels.theReserve Priest [] { games = 20, atLeast = 18 } [ ( [ ( 3, Sapper ), ( 9, Footman ) ], "East" ), ( [ ( 6, Priest ), ( 12, Footman ) ], "West" ) ]
    , Forbidden Levels.watch Catapult [] { games = 20, atLeast = 18 } [ ( [ ( 4, Catapult ), ( 10, Footman ) ], "South" ) ]
    , Forbidden Levels.lastKeep Catapult [ ( Catapult, TwoSteps Former Former ) ] { games = 20, atLeast = 18 } [ ( [ ( 4, Catapult ) ], "West" ), ( [ ( 4, Catapult ), ( 16, Footman ) ], "West" ) ]
    ]


winsForbidden : Level -> Forbidden -> Int
winsForbidden level army =
    let
        waves : List Army
        waves =
            List.map (\( force, road ) -> List.concatMap (\( count, kind ) -> List.repeat count ( kind, road )) force) army.waves
    in
    List.range 1 army.without.games
        |> List.filter (\seed -> Game.status (Siege.playOutTrained (List.foldl (\( kind, training ) -> Armory.withTraining kind training) Armory.untrained army.trained) level waves (Random.initialSeed seed)) == Over Victory)
        |> List.length


{-| The level with every limit but this kind's (itself if that were rejected, so
the test that uses it would fail).
-}
withoutLimit : UnitKind -> Level -> Level
withoutLimit kind given =
    let
        shipped : Level.Definition
        shipped =
            Level.definition given
    in
    Level.fromDefinition { shipped | unitLimits = liftedFor kind shipped.unitLimits }
        |> Result.withDefault given


liftedFor : UnitKind -> Level.UnitLimits -> Level.UnitLimits
liftedFor kind limits =
    case kind of
        Footman ->
            { limits | footman = Nothing }

        Ram ->
            { limits | ram = Nothing }

        Scout ->
            { limits | scout = Nothing }

        Shieldbearer ->
            { limits | shieldbearer = Nothing }

        Sapper ->
            { limits | sapper = Nothing }

        Catapult ->
            { limits | catapult = Nothing }

        Priest ->
            { limits | priest = Nothing }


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


{-| Whether one kind alone, trained so, wins on any seed, however much of the
first wave's money it saves. Orders that the money or the level's limit doesn't
cover are refused when played.
-}
winsAlone : Level -> UnitKind -> Training -> List String -> Bool
winsAlone level kind training roads =
    let
        cost : Int
        cost =
            (Unit.stats kind).cost

        most : Int
        most =
            (Level.budget level + List.sum (List.map .budget (Level.waves level))) // cost

        ( tries, inWaveOne ) =
            if List.isEmpty (Level.waves level) then
                ( 5, [ most ] )

            else
                ( 3, [ most, Level.budget level // cost // 2, 10 ] )

        armies : Int -> List Army
        armies first =
            List.indexedMap
                (\wave road ->
                    List.repeat
                        (if wave == 0 then
                            first

                         else
                            most
                        )
                        ( kind, road )
                )
                roads
    in
    inWaveOne
        |> List.any
            (\first ->
                List.range 1 tries
                    |> List.any (\seed -> Game.status (Siege.playOutTrained (trainedIn kind training) level (armies first) (Random.initialSeed seed)) == Over Victory)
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
