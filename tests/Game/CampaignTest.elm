module Game.CampaignTest exposing (suite)

import Expect
import Fuzz exposing (Fuzzer)
import Game.Campaign as Campaign exposing (Campaign, Standing(..))
import Game.Level as Level exposing (Level)
import Support.Levels exposing (first, second, third, threeLevels)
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
                        List.map Level.name Level.all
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
        ]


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
