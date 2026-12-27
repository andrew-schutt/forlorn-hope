module ArmySearch exposing (suite)

{-| Army search: plays random armies on each level and reports the best
ones found, so cheap or one-sided wins (like ram spam) show up before a
player finds them. Not part of the test suite; `search.sh` copies this
file into `tests/` for one run and removes it again, the way `run.sh`
runs the balance report. It plays games with `Support.Siege`, the same
helper the par-army tests use, with no commands used.

Each random army keeps to the level's budget and unit limits: one to
three of the kinds the level offers, bought in groups (all of one kind,
then the next), each group on a lane of its own or all on one lane. A
level with waves gets one army per wave, each from what that wave can
spend.

Every army is played on `quickSeeds`; the best are played again on
`fullSeeds`. The report is delivered as "failure" messages, the only way
elm-test prints a computed string: one test per level, so elm-test spreads
the levels over the machine's cores.

It also reports what a level's goals (`Level.goals`) can be set to: the most
budget left and the most units surviving that some army reaches on at
least 4 of the quick seeds. Half the armies spend only part of the money, so
thrifty wins are looked for too.

`search.sh` can set `onlyLevel` (a level's name), `armiesPerLevel` and
`trainedAs`: every unit kind's training, "" for none, or "former" or
"latter" (or both steps, such as "former latter").

-}

import Expect
import Game exposing (Game, Outcome(..), Status(..))
import Game.Armory as Armory exposing (Choice(..), Training(..), Upgrades)
import Game.Lane as Lane
import Game.Level as Level exposing (Level)
import Game.Levels as Levels
import Game.Unit as Unit exposing (UnitKind)
import Random
import Support.Siege as Siege exposing (Army)
import Test exposing (Test)


onlyLevel : String
onlyLevel =
    ""


armiesPerLevel : Int
armiesPerLevel =
    80


trainedAs : String
trainedAs =
    ""


upgrades : Upgrades
upgrades =
    let
        choice : String -> Choice
        choice word =
            if word == "latter" then
                Latter

            else
                Former

        training : Training
        training =
            case String.words trainedAs of
                [ first, second ] ->
                    TwoSteps (choice first) (choice second)

                [ "" ] ->
                    Untrained

                [ first ] ->
                    OneStep (choice first)

                _ ->
                    Untrained
    in
    List.foldl (\kind -> Armory.withTraining kind training) Armory.untrained Unit.all


quickSeeds : List Int
quickSeeds =
    List.range 1 5


fullSeeds : List Int
fullSeeds =
    List.range 1 20


{-| How many of the best armies are played again on `fullSeeds`.
-}
bestShown : Int
bestShown =
    5


suite : Test
suite =
    let
        chosen : List Level
        chosen =
            List.filter (\level -> onlyLevel == "" || Level.name level == onlyLevel) Levels.all
    in
    Test.describe "army search"
        (List.indexedMap
            (\index level ->
                Test.test (Level.name level) <|
                    \_ ->
                        Expect.fail
                            ("ARMY SEARCH LEVEL "
                                ++ String.fromInt (index + 1)
                                ++ " OF "
                                ++ String.fromInt (List.length chosen)
                                ++ "\n"
                                ++ report level
                            )
            )
            chosen
        )


type alias Tried =
    { armies : List Army
    , cost : Int
    , quickWins : Int
    , usualSavings : Int
    , usualSurvivors : Int
    }


{-| What at least 4 of 5 games reach: the second lowest, a loss counting as
nothing.
-}
usual : List Int -> Int
usual results =
    results |> List.sort |> List.drop 1 |> List.head |> Maybe.withDefault 0


report : Level -> String
report level =
    let
        tried : List Tried
        tried =
            Random.step (Random.list armiesPerLevel (campaignGenerator level)) (Random.initialSeed 2026)
                |> Tuple.first
                |> unique
                |> List.map
                    (\armies ->
                        let
                            victories : List (Maybe Game)
                            victories =
                                List.map (\seed -> winOf level armies seed) quickSeeds

                            measure : (Game -> Int) -> Int
                            measure look =
                                usual (List.map (Maybe.map look >> Maybe.withDefault 0) victories)
                        in
                        { armies = armies
                        , cost = List.sum (List.map costOf (List.concat armies))
                        , quickWins = List.length (List.filterMap identity victories)
                        , usualSavings = measure Game.savings
                        , usualSurvivors = measure Game.survivors
                        }
                    )

        winners : List Tried
        winners =
            List.filter (\one -> one.quickWins * 5 >= List.length quickSeeds * 4) tried

        best : List Tried
        best =
            tried
                |> List.sortBy (\one -> ( negate one.quickWins, one.cost ))
                |> List.take bestShown

        oneKind : List Tried
        oneKind =
            List.filter (\one -> List.length (kindsIn one) == 1) winners

        line : Tried -> String
        line one =
            "  "
                ++ String.fromInt (List.length (List.filterMap (winOf level one.armies) fullSeeds))
                ++ "/"
                ++ String.fromInt (List.length fullSeeds)
                ++ "  cost "
                ++ String.fromInt one.cost
                ++ "  "
                ++ describe one.armies
    in
    String.join "\n"
        ([ Level.name level
            ++ ": "
            ++ String.fromInt (List.length tried)
            ++ " different armies tried, "
            ++ String.fromInt (List.length winners)
            ++ " won at least 4 of 5 seeds"
            ++ (case List.head (List.sortBy .cost winners) of
                    Just cheapest ->
                        "; cheapest such winner costs " ++ String.fromInt cheapest.cost ++ " of " ++ String.fromInt (Level.budget level + List.sum (List.map .budget (Level.waves level)))

                    Nothing ->
                        ""
               )
         , " goals within reach: " ++ highestOf .usualSavings tried ++ " budget left; " ++ highestOf .usualSurvivors tried ++ " survivors (now " ++ String.fromInt (Level.goals level).budgetLeft ++ " and " ++ String.fromInt (Level.goals level).survivors ++ ")"
         , " best found (wins on " ++ String.fromInt (List.length fullSeeds) ++ " seeds):"
         ]
            ++ List.map line best
            ++ (if List.isEmpty oneKind then
                    [ " no army of a single kind won." ]

                else
                    " ARMIES OF A SINGLE KIND THAT WON:" :: List.map line (List.take bestShown oneKind)
               )
        )
        ++ "\n"


{-| The game this army wins on this seed, if it does.
-}
winOf : Level -> List Army -> Int -> Maybe Game
winOf level armies seed =
    let
        played : Game
        played =
            Siege.playOutTrained upgrades level armies (Random.initialSeed seed)
    in
    if Game.status played == Over Victory then
        Just played

    else
        Nothing


{-| The highest of a measure, and the army that reached it.
-}
highestOf : (Tried -> Int) -> List Tried -> String
highestOf measure tried =
    case List.reverse (List.sortBy measure tried) of
        highest :: _ ->
            if measure highest > 0 then
                String.fromInt (measure highest) ++ " (" ++ describe highest.armies ++ ")"

            else
                "none"

        [] ->
            "none"


{-| Each army once, in the order first drawn.
-}
unique : List (List Army) -> List (List Army)
unique =
    List.foldl
        (\armies seen ->
            if List.member armies seen then
                seen

            else
                seen ++ [ armies ]
        )
        []


kindsIn : Tried -> List UnitKind
kindsIn one =
    List.foldl
        (\( kind, _ ) seen ->
            if List.member kind seen then
                seen

            else
                seen ++ [ kind ]
        )
        []
        (List.concat one.armies)


costOf : ( UnitKind, String ) -> Int
costOf ( kind, _ ) =
    (Unit.stats kind).cost


{-| "4 Ram > North, 8 Footman > North | 6 Footman > Road": runs of the
same kind on the same lane; waves are separated by "|".
-}
describe : List Army -> String
describe armies =
    armies
        |> List.map
            (\army ->
                if List.isEmpty army then
                    "nothing"

                else
                    runs army
                        |> List.map (\( count, ( kind, lane ) ) -> String.fromInt count ++ " " ++ (Unit.stats kind).name ++ " > " ++ lane)
                        |> String.join ", "
            )
        |> String.join " | "


runs : Army -> List ( Int, ( UnitKind, String ) )
runs army =
    List.foldr
        (\order sofar ->
            case sofar of
                ( count, last ) :: rest ->
                    if last == order then
                        ( count + 1, last ) :: rest

                    else
                        ( 1, order ) :: sofar

                [] ->
                    [ ( 1, order ) ]
        )
        []
        army



-- RANDOM ARMIES


{-| One army per wave. Each wave spends what it can: the level's budget
for the first, then what the earlier armies left plus the wave's budget.
-}
campaignGenerator : Level -> Random.Generator (List Army)
campaignGenerator level =
    let
        budgets : List Int
        budgets =
            Level.budget level :: List.map .budget (Level.waves level)
    in
    List.foldl
        (\waveBudget soFar ->
            soFar
                |> Random.andThen
                    (\( armies, left, bought ) ->
                        Random.weighted ( 3, 100 ) [ ( 1, 90 ), ( 1, 80 ), ( 1, 70 ) ]
                            |> Random.andThen (\percent -> armyGenerator level ((left + waveBudget) * percent // 100) bought)
                            |> Random.map
                                (\army ->
                                    ( armies ++ [ army ]
                                    , left + waveBudget - List.sum (List.map costOf army)
                                    , bought ++ List.map Tuple.first army
                                    )
                                )
                    )
        )
        (Random.constant ( [], 0, [] ))
        budgets
        |> Random.map (\( armies, _, _ ) -> armies)


{-| An army that `money` buys, keeping to the level's limits given what
was `bought` in earlier waves.
-}
armyGenerator : Level -> Int -> List UnitKind -> Random.Generator Army
armyGenerator level money bought =
    let
        offered : List UnitKind
        offered =
            Level.units level

        laneNames : List String
        laneNames =
            List.map Lane.name (Level.lanes level)
    in
    Random.map4
        (\kinds weights oneLane groupLanes ->
            let
                -- Share the money out by weight, then buy whole units
                -- of each kind in turn, within the kind's limit.
                totalWeight : Int
                totalWeight =
                    max 1 (List.sum (List.take (List.length kinds) weights))

                allowedOf : UnitKind -> Int
                allowedOf kind =
                    case Level.unitLimit kind level of
                        Just most ->
                            max 0 (most - List.length (List.filter ((==) kind) bought))

                        Nothing ->
                            money

                firstCounts : List ( UnitKind, Int )
                firstCounts =
                    List.map2
                        (\kind weight ->
                            ( kind, min (allowedOf kind) (money * weight // totalWeight // max 1 (Unit.stats kind).cost) )
                        )
                        kinds
                        weights

                -- Spend what the shares left over on more of the same
                -- kinds, in order, within their limits.
                counts : List ( UnitKind, Int )
                counts =
                    List.foldl
                        (\( kind, count ) ( done, left ) ->
                            let
                                cost : Int
                                cost =
                                    max 1 (Unit.stats kind).cost

                                more : Int
                                more =
                                    min (allowedOf kind - count) (left // cost)
                            in
                            ( done ++ [ ( kind, count + more ) ], left - more * cost )
                        )
                        ( [], money - List.sum (List.map (\( kind, count ) -> count * (Unit.stats kind).cost) firstCounts) )
                        firstCounts
                        |> Tuple.first
            in
            List.map2
                (\( kind, count ) groupLane ->
                    List.repeat count
                        ( kind
                        , if oneLane then
                            pick laneNames 0

                          else
                            pick laneNames groupLane
                        )
                )
                counts
                groupLanes
                |> List.concat
        )
        (kindsGenerator offered)
        (Random.list 3 (Random.int 1 6))
        (Random.weighted ( 2, True ) [ ( 1, False ) ])
        (Random.list 3 (Random.int 0 (List.length laneNames - 1)))
        |> Random.andThen
            (\army ->
                -- All on one lane: pick which.
                Random.int 0 (List.length laneNames - 1)
                    |> Random.map
                        (\laneIndex ->
                            if List.all (\( _, lane ) -> lane == pick laneNames 0) army then
                                List.map (\( kind, _ ) -> ( kind, pick laneNames laneIndex )) army

                            else
                                army
                        )
            )


{-| One to three different kinds the level offers, in a random order.
-}
kindsGenerator : List UnitKind -> Random.Generator (List UnitKind)
kindsGenerator offered =
    Random.int 1 (min 3 (List.length offered))
        |> Random.andThen
            (\count ->
                shuffled offered |> Random.map (List.take count)
            )


shuffled : List a -> Random.Generator (List a)
shuffled items =
    Random.list (List.length items) (Random.float 0 1)
        |> Random.map
            (\keys ->
                List.map2 Tuple.pair keys items
                    |> List.sortBy Tuple.first
                    |> List.map Tuple.second
            )


pick : List String -> Int -> String
pick names index =
    case List.drop index names of
        name :: _ ->
            name

        [] ->
            ""
