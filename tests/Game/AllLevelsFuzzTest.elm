module Game.AllLevelsFuzzTest exposing (suite)

{-| The game's invariants on every shipped level (`Level.all`), not just
the fuzz level in `GameTest` (Phase 7, from the 2026-12-12 audit).

Each game buys a random army for every wave from the level's own units
and lanes, starts the wave and runs it long enough to finish, then plays
a few random actions (which may try units the level doesn't offer). Every
state the game passes through, one per tick or action, is checked against
the rules below, and so is every pair of states in a row.

Two tests per level: the invariants as a plain fuzz test (so the weekly
long run's `--fuzz 2000` raises its runs), and a distribution check with
its own fixed runs, so the invariants can't pass by never reaching
combat. (elm-test ignores `--fuzz` for a test that sets its own runs, and
only such a test can check a distribution.)

-}

import Dict exposing (Dict)
import Expect
import Fuzz exposing (Fuzzer)
import Game exposing (Game, Status(..))
import Game.Level as Level exposing (Lane, Level)
import Game.Tower as Tower
import Game.Unit as Unit exposing (UnitKind)
import Length exposing (Length)
import Quantity
import Random
import Test exposing (Test)
import Test.Distribution


suite : Test
suite =
    Test.describe "every shipped level, under random armies"
        [ Test.test "covers all fifteen shipped levels" <|
            \_ ->
                List.length Level.all
                    |> Expect.equal 15
        , Test.describe "invariants hold in every state"
            (List.map
                (\level ->
                    Test.fuzz (campaignFuzzer level) (Level.name level) <|
                        \campaign ->
                            firstProblem level campaign
                                |> Expect.equal Nothing
                )
                Level.all
            )
        , Test.describe "games reach combat"
            (List.map
                (\level ->
                    Test.fuzzWith { runs = 50, distribution = reachesCombat level } (campaignFuzzer level) (Level.name level) <|
                        \_ -> Expect.pass
                )
                Level.all
            )
        ]



-- GAMES


type Action
    = Deploy UnitKind Lane
    | Start
    | Tick Int


{-| One army per wave (bought, then the wave started and run long enough
to finish), then a few random actions.
-}
type alias Campaign =
    { armies : List (List ( UnitKind, Lane ))
    , afterwards : List Action
    }


campaignFuzzer : Level -> Fuzzer Campaign
campaignFuzzer level =
    let
        order : Fuzzer ( UnitKind, Lane )
        order =
            Fuzz.pair (Fuzz.oneOfValues (Level.units level)) (Fuzz.oneOfValues (Level.lanes level))

        -- From half to a few more than the units the level's whole
        -- budget buys, so most armies spend it all, some orders are
        -- refused, and some games stall with money left. (From none at
        -- all, the keep, a gate or a tower was damaged in only 8% of
        -- games on Two Roads; from half, 21%.)
        mostOrders : Int
        mostOrders =
            moneyOf level // cheapest level + 3

        action : Fuzzer Action
        action =
            Fuzz.oneOf
                [ Fuzz.map2 Deploy (Fuzz.oneOfValues Unit.all) (Fuzz.oneOfValues (Level.lanes level))
                , Fuzz.constant Start
                , Fuzz.map Tick (Fuzz.intRange 0 300)
                ]
    in
    Fuzz.map2 Campaign
        (Fuzz.listOfLength (1 + List.length (Level.waves level)) (Fuzz.listOfLengthBetween (mostOrders // 2) mostOrders order))
        (Fuzz.listOfLengthBetween 0 6 action)


actions : Campaign -> List Action
actions campaign =
    List.concatMap (\army -> List.map (\( kind, lane ) -> Deploy kind lane) army ++ [ Start, Tick 3000 ]) campaign.armies
        ++ campaign.afterwards


apply : Action -> Game -> Game
apply action game =
    case action of
        Deploy kind lane ->
            Game.deploy kind lane game

        Start ->
            Game.startAssault game

        Tick n ->
            Game.steps n game


describe : Action -> String
describe action =
    case action of
        Deploy kind lane ->
            "deploy " ++ (Unit.stats kind).name ++ " on " ++ lane.name

        Start ->
            "start"

        Tick n ->
            "tick " ++ String.fromInt n


start : Level -> Game
start level =
    Game.init level (Random.initialSeed 2026)


{-| Play the campaign, showing `look` every state the game passes through
next to the one before it (one per action or tick), and stop at the first
thing it finds. When nothing can happen until the player acts, the rest
of a `Tick n` runs as one jump: ticking it one at a time would only cost
time, and the jump is still checked.
-}
search : (Game -> Game -> Maybe String) -> Level -> Campaign -> Maybe String
search look level campaign =
    let
        visit : Game -> Game -> Result String Game
        visit before after =
            case look before after of
                Just found ->
                    Err found

                Nothing ->
                    Ok after

        ticks : Int -> Game -> Result String Game
        ticks n game =
            if n <= 0 then
                Ok game

            else if waitsForPlayer game then
                visit game (Game.steps n game)

            else
                -- A `case`, not `Result.andThen`, so Elm compiles this
                -- into a loop: 3000 nested calls overflow the stack.
                case visit game (Game.steps 1 game) of
                    Ok after ->
                        ticks (n - 1) after

                    Err found ->
                        Err found

        step : Action -> Game -> Result String Game
        step action game =
            case action of
                Tick n ->
                    ticks n game

                _ ->
                    visit game (apply action game)
    in
    case
        List.foldl
            (\( index, action ) played ->
                Result.andThen (step action >> Result.mapError (\found -> "action " ++ String.fromInt (index + 1) ++ " (" ++ describe action ++ "): " ++ found)) played
            )
            (Ok (start level))
            (List.indexedMap Tuple.pair (actions campaign))
    of
        Err found ->
            Just found

        Ok _ ->
            Nothing



-- INVARIANTS


{-| The first rule broken, if any. Checking as the game is played (rather
than keeping every state) keeps memory flat.
-}
firstProblem : Level -> Campaign -> Maybe String
firstProblem level campaign =
    stateProblem level (start level)
        |> orElse (\_ -> search (\before after -> stateProblem level after |> orElse (\_ -> pairProblem before after)) level campaign)


orElse : (() -> Maybe a) -> Maybe a -> Maybe a
orElse next first =
    case first of
        Just _ ->
            first

        Nothing ->
            next ()


{-| Rules about one state. Each is a description and whether it holds.
-}
stateProblem : Level -> Game -> Maybe String
stateProblem level game =
    let
        units : List Game.Unit
        units =
            Game.units game

        ordered : List UnitKind
        ordered =
            List.map .kind units ++ List.map .kind (Game.waiting game)

        costOf : UnitKind -> Int
        costOf kind =
            (Unit.stats kind).cost

        gateMaxHp : Game.Gate -> Maybe Int
        gateMaxHp gate =
            Level.gates level |> List.filter (\site -> site.tile == gate.tile) |> List.head |> Maybe.map .hp
    in
    [ ( "the budget went negative", Game.budget game >= 0 )
    , ( "money was made: budget plus the cost of every unit on the field or waiting is more than the money of the waves begun"
      , Game.budget game + List.sum (List.map costOf ordered) <= moneyBegun game
      )
    , ( "a unit's HP left 0 to its kind's maximum"
      , List.all (\unit -> unit.hp >= 0 && unit.hp <= (Unit.stats unit.kind).maxHp) units
      )
    , ( "a unit the level doesn't offer is on the field or waiting"
      , List.all (\kind -> List.member kind (Level.units level)) ordered
      )
    , ( "a unit is on a lane that isn't the level's"
      , List.all (\unit -> List.member unit.lane (Level.lanes level)) units
      )
    , ( "more units on the field than the cap", List.length units <= Game.maxUnitsOnField )
    , ( "more units on the field than the money of the waves begun buys"
      , List.length units <= moneyBegun game // cheapest level
      )
    , ( "more of a kind on the field or waiting than the level's limit"
      , Level.units level
            |> List.all
                (\kind ->
                    case Level.unitLimit kind level of
                        Just most ->
                            List.length (List.filter ((==) kind) ordered) <= most

                        Nothing ->
                            True
                )
      )
    , ( "a standing tower's HP left 1 to its kind's maximum, or its cooldown went negative"
      , Game.towers game
            |> List.all
                (\tower ->
                    case tower.condition of
                        Game.Standing { hp, cooldown } ->
                            hp >= 1 && hp <= (Tower.stats tower.kind).maxHp && cooldown >= 0

                        Game.Destroyed ->
                            True
                )
      )
    , ( "a gate's HP left 1 to the HP the level gave it, or a gate stands where the level has none"
      , Game.gates game |> List.all (\gate -> gate.hp >= 1 && gate.hp <= gate.maxHp && gateMaxHp gate == Just gate.maxHp)
      )
    , ( "the keep's HP left 0 to the level's", Game.keepHp game >= 0 && Game.keepHp game <= Level.keepHp level )
    , ( "more live bolts than the cap", List.length (Game.shots game) <= Game.maxShots )
    , ( "the wave left 1 to the level's count", Game.wave game >= 1 && Game.wave game <= Game.waveCount game )
    ]
        |> List.filter (\( _, holds ) -> not holds)
        |> List.head
        |> Maybe.map Tuple.first


{-| Rules about a state and the one after it.
-}
pairProblem : Game -> Game -> Maybe String
pairProblem before after =
    let
        progressBefore : Dict Int Length
        progressBefore =
            Game.units before |> List.map (\unit -> ( unit.id, unit.progress )) |> Dict.fromList
    in
    [ ( "a unit's progress along its lane went down"
      , Game.units after
            |> List.all
                (\later ->
                    case Dict.get later.id progressBefore of
                        Just earlier ->
                            later.progress |> Quantity.greaterThanOrEqualTo earlier

                        Nothing ->
                            True
                )
      )
    , ( "a destroyed tower stood again, or a standing tower gained HP", List.all (towerHeld (Game.towers before)) (Game.towers after) )
    , ( "a gate gained HP, or a broken gate stood again"
      , Game.gates after
            |> List.all
                (\later ->
                    List.any (\earlier -> earlier.tile == later.tile && earlier.hp >= later.hp) (Game.gates before)
                )
      )
    , ( "the keep healed", Game.keepHp after <= Game.keepHp before )
    , ( "the wave went back", Game.wave after >= Game.wave before )
    , ( "a finished game changed", not (isOver before) || after == before )
    ]
        |> List.filter (\( _, holds ) -> not holds)
        |> List.head
        |> Maybe.map Tuple.first


towerHeld : List Game.Tower -> Game.Tower -> Bool
towerHeld earlierTowers later =
    case ( List.filter (\earlier -> earlier.tile == later.tile) earlierTowers, later.condition ) of
        ( { condition } :: _, Game.Standing now ) ->
            case condition of
                Game.Standing earlier ->
                    now.hp <= earlier.hp

                Game.Destroyed ->
                    False

        _ ->
            True


{-| Nothing can happen until the player acts: planning, a break between
waves, an assault stalled with budget left but nothing on the field, or a
finished game.
-}
waitsForPlayer : Game -> Bool
waitsForPlayer game =
    case Game.status game of
        Assault ->
            Game.isStalled game

        _ ->
            True


isOver : Game -> Bool
isOver game =
    case Game.status game of
        Over _ ->
            True

        _ ->
            False


{-| The level's budget plus the budgets of every wave begun so far.
-}
moneyBegun : Game -> Int
moneyBegun game =
    Level.budget (Game.level game)
        + List.sum (List.map .budget (List.take (Game.wave game - 1) (Level.waves (Game.level game))))


{-| The level's budget plus every wave's.
-}
moneyOf : Level -> Int
moneyOf level =
    Level.budget level + List.sum (List.map .budget (Level.waves level))


cheapest : Level -> Int
cheapest level =
    Level.units level |> List.map (\kind -> (Unit.stats kind).cost) |> List.minimum |> Maybe.withDefault 1



-- COMBAT


{-| So the invariants are really exercised on every level: a tower hurts
a unit, the attackers damage the defence, and the game ends.

The floors sit far under the measured rates (2026-12-12, 100 games a
level: a unit hurt in 100% on every level; the defence damaged in 21% on
Two Roads, 38% on The Long Way, 41% on Kill Zone, 50% on Drawing Fire
and 91-100% elsewhere; the game ending in 70-100%). elm-test only
accepts a floor once it is all but certain (one false pass in a billion),
so a floor near the real rate makes it play thousands of games.

-}
reachesCombat : Level -> Test.Distribution Campaign
reachesCombat level =
    Test.expectDistribution
        [ ( Test.Distribution.atLeast 50, "a tower hurts a unit", unitHurt level )
        , ( Test.Distribution.atLeast 2, "the keep, a gate or a tower is damaged", defenceDamaged level )
        , ( Test.Distribution.atLeast 20, "the game ends", seen isOver level )
        ]


{-| At some tick a unit on the field has less than its kind's maximum HP.
Only the defence takes units' HP (a priest may heal it back later, so
the final state isn't enough).
-}
unitHurt : Level -> Campaign -> Bool
unitHurt =
    seen (Game.units >> List.any (\unit -> unit.hp < (Unit.stats unit.kind).maxHp))


{-| At some tick the keep, a gate or a tower has less HP than it started
with, or a gate or tower is gone.
-}
defenceDamaged : Level -> Campaign -> Bool
defenceDamaged level campaign =
    let
        towerHurt : Game.Tower -> Bool
        towerHurt tower =
            case tower.condition of
                Game.Standing { hp } ->
                    hp < (Tower.stats tower.kind).maxHp

                Game.Destroyed ->
                    True
    in
    seen
        (\game ->
            (Game.keepHp game < Level.keepHp level)
                || List.any towerHurt (Game.towers game)
                || (List.length (Game.gates game) < List.length (Level.gates level))
                || List.any (\gate -> gate.hp < gate.maxHp) (Game.gates game)
        )
        level
        campaign


{-| Whether some state of the game passes the test. Stops looking at the
first that does.
-}
seen : (Game -> Bool) -> Level -> Campaign -> Bool
seen isIt level campaign =
    search
        (\_ after ->
            if isIt after then
                Just "seen"

            else
                Nothing
        )
        level
        campaign
        /= Nothing
