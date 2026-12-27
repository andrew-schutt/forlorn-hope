module Game.CampaignTest exposing (suite)

import Dict
import Expect
import Fuzz exposing (Fuzzer)
import Game.Campaign as Campaign exposing (Campaign, Standing(..))
import Game.Level as Level exposing (Level)
import Game.Levels as Levels
import Support.Fixtures exposing (first, second, third, threeLevels)
import Test exposing (Test)


suite : Test
suite =
    Test.describe "Game.Campaign"
        [ Test.test "at the start only the first level is open; the rest are locked" <|
            \_ ->
                Campaign.start threeLevels
                    |> standings
                    |> Expect.equal [ Open, Locked, Locked ]
        , Test.test "winning the open level marks it won and opens the next" <|
            \_ ->
                Campaign.start threeLevels
                    |> Campaign.recordWin first
                    |> standings
                    |> Expect.equal [ Won, Open, Locked ]
        , Test.test "winning a locked level changes nothing" <|
            \_ ->
                Campaign.start threeLevels
                    |> Campaign.recordWin third
                    |> standings
                    |> Expect.equal [ Open, Locked, Locked ]
        , Test.test "winning a level again changes nothing" <|
            \_ ->
                Campaign.start threeLevels
                    |> Campaign.recordWin first
                    |> Campaign.recordWin first
                    |> standings
                    |> Expect.equal [ Won, Open, Locked ]
        , Test.test "winning a level that isn't in the campaign changes nothing" <|
            \_ ->
                Campaign.start (List.take 2 threeLevels)
                    |> Campaign.recordWin third
                    |> standings
                    |> Expect.equal [ Open, Locked ]
        , Test.test "after the last level is won, every level is won" <|
            \_ ->
                Campaign.start threeLevels
                    |> Campaign.recordWin first
                    |> Campaign.recordWin second
                    |> Campaign.recordWin third
                    |> standings
                    |> Expect.equal [ Won, Won, Won ]
        , Test.test "a level's standing, or Nothing if it isn't in the campaign" <|
            \_ ->
                let
                    campaign : Campaign
                    campaign =
                        Campaign.start (List.take 2 threeLevels) |> Campaign.recordWin first
                in
                List.map (\level -> Campaign.standing level campaign) threeLevels
                    |> Expect.equal [ Just Won, Just Open, Nothing ]
        , Test.test "a level can be played when it is won or open, not when locked or not in the campaign" <|
            \_ ->
                let
                    campaign : Campaign
                    campaign =
                        Campaign.start (List.take 2 threeLevels) |> Campaign.recordWin first
                in
                List.map (\level -> Campaign.canPlay level campaign) threeLevels
                    |> Expect.equal [ True, True, False ]
        , Test.test "a level listed twice is kept once, so the campaign can always be finished" <|
            \_ ->
                Campaign.start [ first, second, first, second, third ]
                    |> Campaign.levels
                    |> List.map Tuple.first
                    |> Expect.equal threeLevels
        , Test.test "the level after a given one, if there is one" <|
            \_ ->
                List.map (\level -> Campaign.next level (Campaign.start threeLevels)) threeLevels
                    |> Expect.equal [ Just second, Just third, Nothing ]
        , Test.fuzz winsFuzzer "whatever is won, in any order: won levels come first, then at most one open level, then locked ones" <|
            \wins ->
                List.foldl Campaign.recordWin (Campaign.start threeLevels) wins
                    |> standings
                    |> Expect.all
                        [ \found -> List.sortBy rank found |> Expect.equal found
                        , \found -> List.filter ((==) Open) found |> List.length |> Expect.atMost 1
                        , \found ->
                            -- Something is open unless everything is won.
                            (List.member Open found || List.all ((==) Won) found)
                                |> Expect.equal True
                        ]
        , Test.fuzz winsFuzzer "winning never locks a level or takes a win away" <|
            \wins ->
                let
                    before : Campaign
                    before =
                        List.foldl Campaign.recordWin (Campaign.start threeLevels) wins
                in
                List.map2 (\old new -> rank new <= rank old)
                    (standings before)
                    (standings (Campaign.recordWin second before))
                    |> List.all identity
                    |> Expect.equal True
        , Test.test "the built-in levels have distinct names, so each is told apart in the campaign" <|
            \_ ->
                let
                    names : List String
                    names =
                        List.map Level.name Levels.all
                in
                List.length
                    (List.foldl
                        (\name seen ->
                            if List.member name seen then
                                seen

                            else
                                name :: seen
                        )
                        []
                        names
                    )
                    |> Expect.equal (List.length names)
        , saving
        , bestResults
        ]


{-| What is saved between visits: the names of the won levels (names, so a
save still means the same levels if levels are added or reordered later).
-}
saving : Test
saving =
    let
        campaignAfter : List Level -> Campaign
        campaignAfter wins =
            List.foldl Campaign.recordWin (Campaign.start threeLevels) wins
    in
    Test.describe "saving and restoring"
        [ Test.test "the won levels' names, in campaign order" <|
            \_ ->
                campaignAfter [ first, second ]
                    |> Campaign.wonNames
                    |> Expect.equal [ "First", "Second" ]
        , Test.test "nothing won saves no names" <|
            \_ ->
                Campaign.start threeLevels
                    |> Campaign.wonNames
                    |> Expect.equal []
        , Test.fuzz winsFuzzer "restoring a fresh campaign from the saved names gives the same campaign" <|
            \wins ->
                Campaign.start threeLevels
                    |> Campaign.restore (Campaign.progress (campaignAfter wins))
                    |> Expect.equal (campaignAfter wins)
        , Test.test "levels are won in order, so names after a gap are ignored" <|
            \_ ->
                Campaign.start threeLevels
                    |> Campaign.restore (won [ "First", "Third" ])
                    |> standings
                    |> Expect.equal [ Won, Open, Locked ]
        , Test.test "names of levels not in the campaign are ignored, and the order of the names doesn't matter" <|
            \_ ->
                Campaign.start threeLevels
                    |> Campaign.restore (won [ "No Such Level", "Second", "First" ])
                    |> standings
                    |> Expect.equal [ Won, Won, Open ]
        , Test.test "restoring replaces what was won" <|
            \_ ->
                campaignAfter [ first, second, third ]
                    |> Campaign.restore (won [ "First" ])
                    |> standings
                    |> Expect.equal [ Won, Open, Locked ]
        , Test.test "names restore can't use yet are kept, and saved again, so a level inserted later doesn't erase later wins" <|
            \_ ->
                -- As if Second were a new level inserted before Third, which
                -- the player had already won.
                Campaign.start threeLevels
                    |> Campaign.restore (won [ "First", "Third" ])
                    |> Campaign.wonNames
                    |> Expect.equal [ "First", "Third" ]
        , Test.test "winning the inserted level counts the kept wins after it again" <|
            \_ ->
                Campaign.start threeLevels
                    |> Campaign.restore (won [ "First", "Third" ])
                    |> Campaign.recordWin second
                    |> Expect.all
                        [ standings >> Expect.equal [ Won, Won, Won ]
                        , Campaign.wonNames >> Expect.equal [ "First", "Second", "Third" ]
                        ]
        , Test.test "names of levels not in the campaign are kept too (a level removed, or from a later version)" <|
            \_ ->
                Campaign.start threeLevels
                    |> Campaign.restore (won [ "First", "Gone" ])
                    |> Campaign.recordWin second
                    |> Campaign.wonNames
                    |> Expect.equal [ "First", "Second", "Gone" ]
        , Test.test "reset forgets the kept names as well" <|
            \_ ->
                Campaign.start threeLevels
                    |> Campaign.restore (won [ "First", "Third", "Gone" ])
                    |> Campaign.reset
                    |> Campaign.wonNames
                    |> Expect.equal []
        , Test.fuzz winsFuzzer "reset leaves the same levels with nothing won" <|
            \wins ->
                campaignAfter wins
                    |> Campaign.reset
                    |> Expect.equal (Campaign.start threeLevels)
        ]


bestResults : Test
bestResults =
    let
        wonFirst : Campaign
        wonFirst =
            Campaign.start threeLevels |> Campaign.recordWin first
    in
    Test.describe "best results"
        [ Test.test "a won level has none until one is recorded" <|
            \_ ->
                ( Campaign.best first wonFirst, Campaign.best first (wonFirst |> Campaign.recordBest first { budgetLeft = 10, survivors = 4 }) )
                    |> Expect.equal ( Nothing, Just { budgetLeft = 10, survivors = 4 } )
        , Test.fuzz (Fuzz.listOfLengthBetween 1 6 resultFuzzer) "each measure keeps its own best over every victory, whatever their order" <|
            \results ->
                List.foldl (Campaign.recordBest first) wonFirst results
                    |> Campaign.best first
                    |> Expect.equal
                        (Maybe.map2 Campaign.Best
                            (List.maximum (List.map .budgetLeft results))
                            (List.maximum (List.map .survivors results))
                        )
        , Test.test "a level that isn't won records nothing" <|
            \_ ->
                Campaign.start threeLevels
                    |> Campaign.recordBest first { budgetLeft = 10, survivors = 4 }
                    |> Expect.equal (Campaign.start threeLevels)
        , Test.test "one level's best is not another's" <|
            \_ ->
                wonFirst
                    |> Campaign.recordWin second
                    |> Campaign.recordBest second { budgetLeft = 10, survivors = 4 }
                    |> Campaign.best first
                    |> Expect.equal Nothing
        , Test.test "saving and restoring keeps them, also for a win that can't count yet" <|
            \_ ->
                Campaign.start threeLevels
                    |> Campaign.restore { won = [ "First", "Third" ], bests = Dict.fromList [ ( "First", { budgetLeft = 1, survivors = 2 } ), ( "Third", { budgetLeft = 3, survivors = 4 } ) ] }
                    |> Campaign.progress
                    |> (\saved -> Campaign.start threeLevels |> Campaign.restore saved |> Campaign.recordWin second)
                    |> (\campaign -> List.map (\level -> Campaign.best level campaign) threeLevels)
                    |> Expect.equal [ Just { budgetLeft = 1, survivors = 2 }, Nothing, Just { budgetLeft = 3, survivors = 4 } ]
        , Test.test "a saved best for a level that isn't won is dropped" <|
            \_ ->
                Campaign.start threeLevels
                    |> Campaign.restore { won = [ "First" ], bests = Dict.singleton "Second" { budgetLeft = 1, survivors = 2 } }
                    |> Expect.equal wonFirst
        , Test.test "reset forgets them" <|
            \_ ->
                wonFirst
                    |> Campaign.recordBest first { budgetLeft = 10, survivors = 4 }
                    |> Campaign.reset
                    |> Expect.equal (Campaign.start threeLevels)
        ]


resultFuzzer : Fuzzer Campaign.Best
resultFuzzer =
    Fuzz.map2 Campaign.Best (Fuzz.intRange 0 300) (Fuzz.intRange 0 60)


{-| Progress with these levels won and no best results.
-}
won : List String -> Campaign.Progress
won names =
    { won = names, bests = Dict.empty }


{-| Standings in campaign order.
-}
standings : Campaign -> List Standing
standings campaign =
    Campaign.levels campaign |> List.map Tuple.second


{-| Campaign order: won levels first, then open, then locked. A level moving
forward in the campaign gets a smaller number.
-}
rank : Standing -> Int
rank standing =
    case standing of
        Won ->
            0

        Open ->
            1

        Locked ->
            2


winsFuzzer : Fuzzer (List Level)
winsFuzzer =
    Fuzz.listOfLengthBetween 0 8 (Fuzz.oneOfValues threeLevels)
