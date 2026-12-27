module Game.CampaignTest exposing (suite)

import Dict
import Expect
import Fuzz exposing (Fuzzer)
import Game.Armory as Armory exposing (Choice(..), Step(..), Training(..))
import Game.Campaign as Campaign exposing (Campaign, Standing(..))
import Game.Level as Level exposing (Level)
import Game.Levels as Levels
import Game.Unit as Unit exposing (UnitKind(..))
import Support.Armory exposing (trainedIn)
import Support.Fixtures exposing (first, second, third, threeLevels)
import Support.Progress exposing (saved, withReached)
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
        , renown
        , training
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
                    |> Campaign.restore (saved [ "First", "Third" ] (Dict.fromList [ ( "First", { budgetLeft = 1, survivors = 2 } ), ( "Third", { budgetLeft = 3, survivors = 4 } ) ]))
                    |> Campaign.progress
                    |> (\stored -> Campaign.start threeLevels |> Campaign.restore stored |> Campaign.recordWin second)
                    |> (\campaign -> List.map (\level -> Campaign.best level campaign) threeLevels)
                    |> Expect.equal [ Just { budgetLeft = 1, survivors = 2 }, Nothing, Just { budgetLeft = 3, survivors = 4 } ]
        , Test.test "a saved best for a level that isn't won is dropped" <|
            \_ ->
                Campaign.start threeLevels
                    |> Campaign.restore (saved [ "First" ] (Dict.singleton "Second" { budgetLeft = 1, survivors = 2 }))
                    |> Expect.equal wonFirst
        , Test.test "reset forgets them" <|
            \_ ->
                wonFirst
                    |> Campaign.recordBest first { budgetLeft = 10, survivors = 4 }
                    |> Campaign.reset
                    |> Expect.equal (Campaign.start threeLevels)
        ]


{-| The fixture levels' goals are 20 budget left and 3 survivors.
-}
renown : Test
renown =
    let
        earned : Campaign -> Int
        earned =
            Campaign.renown >> .earned

        victory : Level -> Campaign.Best -> Campaign -> Campaign
        victory level result =
            Campaign.recordWin level >> Campaign.recordBest level result
    in
    Test.describe "renown"
        [ Test.test "a win pays 1, and 1 more for each goal reached, at exactly its target" <|
            \_ ->
                [ ( 19, 2 ), ( 20, 2 ), ( 19, 3 ), ( 20, 3 ) ]
                    |> List.map (\( budgetLeft, survivors ) -> Campaign.start threeLevels |> victory first { budgetLeft = budgetLeft, survivors = survivors } |> earned)
                    |> Expect.equal [ 1, 2, 2, 3 ]
        , Test.test "the two goals may be reached in different victories, and a replay pays only what is new" <|
            \_ ->
                Campaign.start threeLevels
                    |> victory first { budgetLeft = 20, survivors = 0 }
                    |> victory first { budgetLeft = 0, survivors = 3 }
                    |> victory first { budgetLeft = 90, survivors = 30 }
                    |> earned
                    |> Expect.equal 3
        , Test.test "winning a locked level pays nothing" <|
            \_ ->
                Campaign.start threeLevels
                    |> victory third { budgetLeft = 90, survivors = 30 }
                    |> earned
                    |> Expect.equal 0
        , Test.fuzz (Fuzz.list (Fuzz.pair (Fuzz.oneOfValues threeLevels) resultFuzzer)) "no victory lowers renown, and three levels never pay more than 9" <|
            \victories ->
                let
                    after : List Int
                    after =
                        List.foldl
                            (\( level, result ) ( campaign, seen ) ->
                                let
                                    now : Campaign
                                    now =
                                        victory level result campaign
                                in
                                ( now, earned now :: seen )
                            )
                            ( Campaign.start threeLevels, [ 0 ] )
                            victories
                            |> Tuple.second
                            |> List.reverse
                in
                ( after, List.all (\amount -> amount <= 9) after )
                    |> Expect.equal ( List.sort after, True )
        , Test.test "a save from before Phase 12 earns the goals its best results meet" <|
            \_ ->
                Campaign.start threeLevels
                    |> Campaign.restore (saved [ "First", "Second" ] (Dict.singleton "First" { budgetLeft = 25, survivors = 5 }))
                    |> earned
                    |> Expect.equal 4
        , Test.test "a goal once reached still pays when the saved best no longer meets it (the level's goals were raised)" <|
            \_ ->
                Campaign.start threeLevels
                    |> Campaign.restore
                        (saved [ "First" ] (Dict.singleton "First" { budgetLeft = 5, survivors = 1 })
                            |> withReached (Dict.singleton "First" { budgetLeft = True, survivors = True })
                        )
                    |> earned
                    |> Expect.equal 3
        , Test.test "a level inserted before a won one takes no renown away" <|
            \_ ->
                Campaign.start threeLevels
                    |> Campaign.restore (saved [ "First", "Third" ] (Dict.singleton "Third" { budgetLeft = 25, survivors = 5 }))
                    |> earned
                    |> Expect.equal 4
        , Test.test "a goal saved for a level that isn't won pays nothing" <|
            \_ ->
                Campaign.start threeLevels
                    |> Campaign.restore (saved [ "First" ] Dict.empty |> withReached (Dict.singleton "Second" { budgetLeft = True, survivors = True }))
                    |> Expect.all [ earned >> Expect.equal 1, Campaign.recordWin second >> earned >> Expect.equal 2 ]
        , Test.test "the goals reached are read per level, and a level not won has none" <|
            \_ ->
                Campaign.start threeLevels
                    |> victory first { budgetLeft = 20, survivors = 0 }
                    |> (\campaign -> List.map (\level -> Campaign.goalsReached level campaign) [ first, second ])
                    |> Expect.equal [ { budgetLeft = True, survivors = False }, { budgetLeft = False, survivors = False } ]
        ]


{-| The fixture levels offer footmen and rams.
-}
training : Test
training =
    let
        -- 3 renown a level.
        withRenownFrom : List Level -> Campaign
        withRenownFrom wins =
            List.foldl (\level -> Campaign.recordWin level >> Campaign.recordBest level { budgetLeft = 20, survivors = 3 }) (Campaign.start threeLevels) wins
    in
    Test.describe "training"
        [ Test.test "a step the renown can't pay for changes nothing" <|
            \_ ->
                Campaign.start threeLevels
                    |> Campaign.train Ram First Former
                    |> Expect.equal (Campaign.start threeLevels)
        , Test.test "a step is paid for from the renown left" <|
            \_ ->
                withRenownFrom [ first, second ]
                    |> Campaign.train Ram First Former
                    |> (\campaign -> ( Campaign.renown campaign, Armory.training Ram (Campaign.upgrades campaign) ))
                    |> Expect.equal ( { earned = 6, left = 3 }, OneStep Former )
        , Test.test "swapping a step costs nothing, even with nothing left" <|
            \_ ->
                withRenownFrom [ first ]
                    |> Campaign.train Ram First Former
                    |> Campaign.train Ram First Latter
                    |> (\campaign -> ( Campaign.renown campaign, Armory.training Ram (Campaign.upgrades campaign) ))
                    |> Expect.equal ( { earned = 3, left = 0 }, OneStep Latter )
        , Test.test "giving a step up returns all it cost, and the second step's cost with it" <|
            \_ ->
                withRenownFrom threeLevels
                    |> Campaign.train Ram First Former
                    |> Campaign.train Ram Second Former
                    |> (\campaign -> [ campaign, Campaign.giveUp Ram Second campaign, Campaign.giveUp Ram First campaign ])
                    |> List.map (Campaign.renown >> .left)
                    |> Expect.equal [ 1, 6, 9 ]
        , Test.test "a kind no level played so far offers can't be trained" <|
            \_ ->
                withRenownFrom threeLevels
                    |> Expect.all
                        [ Campaign.knownKinds >> Expect.equal [ Footman, Ram ]
                        , \campaign -> Campaign.train Catapult First Former campaign |> Expect.equal campaign
                        ]
        , Test.test "a kind first met on a locked level isn't known until that level opens" <|
            \_ ->
                let
                    campaign : Campaign
                    campaign =
                        Campaign.start Levels.all
                in
                [ campaign, Campaign.recordWin Levels.approach campaign ]
                    |> List.map Campaign.knownKinds
                    |> Expect.equal [ [ Footman ], [ Footman, Ram ] ]
        , Test.test "training for a kind whose levels are locked again (a level added before them) can still be given up" <|
            \_ ->
                let
                    allButKillZone : List String
                    allButKillZone =
                        List.map Level.name Levels.all |> List.filter ((/=) "Kill Zone")

                    campaign : Campaign
                    campaign =
                        Campaign.start Levels.all
                            |> Campaign.restore { won = allButKillZone, bests = Dict.empty, reached = Dict.empty, upgrades = trainedIn Priest (OneStep Former) }
                in
                ( Campaign.knownKinds campaign, Campaign.renown campaign |> .left, Campaign.giveUp Priest First campaign |> Campaign.renown |> .left )
                    |> Expect.equal ( [ Footman, Ram, Priest ], 15, 18 )
        , Test.test "with a first step taken, renown for the second is worth a visit" <|
            \_ ->
                let
                    -- Two levels won with every goal pay 6, which both first
                    -- steps cost; each unknown name won pays 1 more.
                    withMore : Int -> Bool
                    withMore more =
                        Campaign.start [ Levels.approach, Levels.twoRoads ]
                            |> Campaign.restore
                                { won = [ "The Approach", "Two Roads" ] ++ List.map String.fromInt (List.range 1 more)
                                , bests = Dict.fromList (List.map (\name -> ( name, { budgetLeft = 999, survivors = 999 } )) [ "The Approach", "Two Roads" ])
                                , reached = Dict.empty
                                , upgrades = Armory.withTraining Ram (OneStep Former) (trainedIn Footman (OneStep Former))
                                }
                            |> Campaign.canTrainMore
                in
                List.map withMore [ 0, 4, 5 ]
                    |> Expect.equal [ False, False, True ]
        , Test.fuzz (Fuzz.list trainingActionFuzzer) "whatever is chosen and given up, the renown left never goes below 0 and the earned never changes" <|
            \chosen ->
                List.foldl identity (withRenownFrom threeLevels) chosen
                    |> Campaign.renown
                    |> Expect.all [ .left >> Expect.atLeast 0, .earned >> Expect.equal 9 ]
        , Test.fuzz (Fuzz.list trainingActionFuzzer) "canTrain says exactly when train changes something" <|
            \chosen ->
                let
                    campaign : Campaign
                    campaign =
                        List.foldl identity (withRenownFrom [ first, second ]) chosen
                in
                Unit.all
                    |> List.concatMap (\kind -> [ ( kind, First, Former ), ( kind, First, Latter ), ( kind, Second, Former ), ( kind, Second, Latter ) ])
                    |> List.filter (\( kind, step, choice ) -> Campaign.canTrain kind step choice campaign /= (Campaign.train kind step choice campaign /= campaign))
                    |> Expect.equal []
        , Test.test "training is saved and restored" <|
            \_ ->
                let
                    trained : Campaign
                    trained =
                        withRenownFrom threeLevels |> Campaign.train Ram First Latter |> Campaign.train Ram Second Former
                in
                Campaign.start threeLevels
                    |> Campaign.restore (Campaign.progress trained)
                    |> Expect.equal trained
        , Test.test "saved training the renown no longer covers is all given up, and the renown is free to spend" <|
            \_ ->
                let
                    before : Campaign.Progress
                    before =
                        saved [ "First" ] Dict.empty
                in
                Campaign.start threeLevels
                    |> Campaign.restore { before | upgrades = trainedIn Ram (OneStep Former) }
                    |> (\campaign -> ( Campaign.renown campaign, Campaign.upgrades campaign ))
                    |> Expect.equal ( { earned = 1, left = 1 }, Armory.untrained )
        , Test.test "resetting progress forgets the training and the renown" <|
            \_ ->
                withRenownFrom threeLevels
                    |> Campaign.train Ram First Former
                    |> Campaign.reset
                    |> Expect.equal (Campaign.start threeLevels)
        ]


trainingActionFuzzer : Fuzzer (Campaign -> Campaign)
trainingActionFuzzer =
    let
        step : Fuzzer Step
        step =
            Fuzz.oneOfValues [ First, Second ]
    in
    Fuzz.oneOf
        [ Fuzz.map3 Campaign.train (Fuzz.oneOfValues Unit.all) step (Fuzz.oneOfValues [ Former, Latter ])
        , Fuzz.map2 Campaign.giveUp (Fuzz.oneOfValues Unit.all) step
        ]


resultFuzzer : Fuzzer Campaign.Best
resultFuzzer =
    Fuzz.map2 Campaign.Best (Fuzz.intRange 0 300) (Fuzz.intRange 0 60)


{-| Progress with these levels won and no best results.
-}
won : List String -> Campaign.Progress
won names =
    saved names Dict.empty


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
