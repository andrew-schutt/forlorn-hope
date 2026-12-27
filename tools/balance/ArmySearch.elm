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
`fullSeeds`. The report is the "failure" message of a single test, the
only way elm-test prints a computed string.

`search.sh` can set `onlyLevel` (a level's name) and `armiesPerLevel`.

-}

import Expect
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
    Test.test "army search" <|
        \_ ->
            Levels.all
                |> List.filter (\level -> onlyLevel == "" || Level.name level == onlyLevel)
                |> List.map report
                |> String.join "\n"
                |> (\text -> Expect.fail ("ARMY SEARCH\n\n" ++ text ++ "\n"))


type alias Tried =
    { armies : List Army
    , cost : Int
    , quickWins : Int
    }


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
                        { armies = armies
                        , cost = List.sum (List.map costOf (List.concat armies))
                        , quickWins = Siege.winsOverWaves quickSeeds level armies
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
                ++ String.fromInt (Siege.winsOverWaves fullSeeds level one.armies)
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
                        armyGenerator level (left + waveBudget) bought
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
