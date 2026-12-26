module Game.Campaign exposing (Best, Campaign, Progress, Standing(..), best, canPlay, levels, next, progress, recordBest, recordWin, reset, restore, standing, start, wonNames)

{-| The campaign: levels played in order. The first level is open; winning a
level opens the next one. Progress is saved between visits as the won
levels' names and each won level's best result (`progress`, `restore`; Phases 9
and 11).

Levels are told apart by equality. `start` keeps only the first copy of a
level listed twice, so every level in a campaign can be told apart and the
campaign can always be finished.

-}

import Dict exposing (Dict)
import Game.Level as Level exposing (Level)


{-| The levels in order, and how many of them have been won. Because levels
are won strictly in order, the won levels are always the first `wonCount`,
so "level 3 won while level 2 is locked" can't be represented.

`kept` holds saved names that `restore` couldn't count yet: a won level
after one that isn't won (as when a level is inserted mid-campaign), or a
level this campaign doesn't have. They are saved again with the rest, so
a save never loses a win, and a kept level counts again as soon as every
level before it is won.

`bests` holds the best result of won levels by name, kept ones included. A
won level can lack one: it was won before results were recorded.

-}
type Campaign
    = Campaign
        { levels : List Level
        , wonCount : Int
        , kept : List String
        , bests : Dict String Best
        }


{-| The best a won level has been played: the most budget left at a victory,
and the most units that survived one (`Game.survivors`). Each is a record of its
own, so they may come from different victories: a thrifty win and a careful
one both count.
-}
type alias Best =
    { budgetLeft : Int
    , survivors : Int
    }


{-| What is saved between visits: the won levels' names (`wonNames`), and
the best results of those that have one.
-}
type alias Progress =
    { won : List String
    , bests : Dict String Best
    }


{-| Where the player stands on one level.

  - `Won`: beaten at least once. It can be played again.
  - `Open`: the next level to beat.
  - `Locked`: an earlier level must be won first.

-}
type Standing
    = Won
    | Open
    | Locked


{-| A new campaign over these levels, with nothing won. A level listed more
than once is kept only where it first appears: a second copy could never be
won (wins are matched to the first), and the campaign would stall there.
-}
start : List Level -> Campaign
start given =
    Campaign
        { levels =
            List.foldl
                (\level kept ->
                    if List.member level kept then
                        kept

                    else
                        kept ++ [ level ]
                )
                []
                given
        , wonCount = 0
        , kept = []
        , bests = Dict.empty
        }


{-| Every level in order, with its standing.
-}
levels : Campaign -> List ( Level, Standing )
levels (Campaign campaign) =
    List.indexedMap (\index level -> ( level, standingAt index campaign.wonCount )) campaign.levels


{-| A level's standing, or `Nothing` if it isn't in this campaign.
-}
standing : Level -> Campaign -> Maybe Standing
standing level (Campaign campaign) =
    indexOf level campaign.levels
        |> Maybe.map (\index -> standingAt index campaign.wonCount)


{-| Whether the player may start this level: it is won or open, not locked,
and it is in the campaign.
-}
canPlay : Level -> Campaign -> Bool
canPlay level campaign =
    case standing level campaign of
        Just Won ->
            True

        Just Open ->
            True

        Just Locked ->
            False

        Nothing ->
            False


{-| The level after this one, if there is one.
-}
next : Level -> Campaign -> Maybe Level
next level (Campaign campaign) =
    indexOf level campaign.levels
        |> Maybe.andThen (\index -> List.head (List.drop (index + 1) campaign.levels))


{-| Note that a level was won. Only winning the open level changes anything:
it becomes won and the next one opens. Winning a level already won, a
locked one, or one not in the campaign changes nothing.
-}
recordWin : Level -> Campaign -> Campaign
recordWin level (Campaign campaign) =
    if indexOf level campaign.levels == Just campaign.wonCount then
        countKept (Campaign { campaign | wonCount = campaign.wonCount + 1 })

    else
        Campaign campaign


{-| Note how a victory went: each measure is kept if it beats the level's
best so far. Only a won level has a best, so for any other this changes
nothing; record the win first.
-}
recordBest : Level -> Best -> Campaign -> Campaign
recordBest level result (Campaign campaign) =
    if standing level (Campaign campaign) == Just Won then
        Campaign
            { campaign
                | bests =
                    Dict.update (Level.name level)
                        (\earlier ->
                            case earlier of
                                Just { budgetLeft, survivors } ->
                                    Just { budgetLeft = max budgetLeft result.budgetLeft, survivors = max survivors result.survivors }

                                Nothing ->
                                    Just result
                        )
                        campaign.bests
            }

    else
        Campaign campaign


{-| A won level's best result, or `Nothing` if it isn't won, or was won
before results were recorded.
-}
best : Level -> Campaign -> Maybe Best
best level (Campaign campaign) =
    if standing level (Campaign campaign) == Just Won then
        Dict.get (Level.name level) campaign.bests

    else
        Nothing


{-| Count the kept names that now follow on from the won levels.
-}
countKept : Campaign -> Campaign
countKept (Campaign campaign) =
    case List.drop campaign.wonCount campaign.levels of
        following :: _ ->
            if List.member (Level.name following) campaign.kept then
                countKept
                    (Campaign
                        { campaign
                            | wonCount = campaign.wonCount + 1
                            , kept = List.filter ((/=) (Level.name following)) campaign.kept
                        }
                    )

            else
                Campaign campaign

        [] ->
            Campaign campaign


{-| The names of the won levels, in campaign order, then the
kept names `restore` couldn't count yet.
-}
wonNames : Campaign -> List String
wonNames (Campaign campaign) =
    (List.take campaign.wonCount campaign.levels |> List.map Level.name) ++ campaign.kept


{-| What to save.
-}
progress : Campaign -> Progress
progress (Campaign campaign) =
    { won = wonNames (Campaign campaign), bests = campaign.bests }


{-| The campaign with the levels this progress says were won. Levels are won in
order, so only the levels before the first one not named count; their
order doesn't matter. The other names are kept, not dropped (see
`Campaign`), so they are saved again and count once the levels before them
are won. Best results are kept for every name won, and for no other. What
was won before is replaced.
-}
restore : Progress -> Campaign -> Campaign
restore saved (Campaign campaign) =
    let
        names : List String
        names =
            saved.won

        wonInOrder : List Level -> Int
        wonInOrder remaining =
            case remaining of
                level :: rest ->
                    if List.member (Level.name level) names then
                        1 + wonInOrder rest

                    else
                        0

                [] ->
                    0

        counted : Int
        counted =
            wonInOrder campaign.levels

        countedNames : List String
        countedNames =
            List.take counted campaign.levels |> List.map Level.name
    in
    Campaign
        { campaign
            | wonCount = counted
            , kept = unique (List.filter (\name -> not (List.member name countedNames)) names)
            , bests = Dict.filter (\name _ -> List.member name names) saved.bests
        }


unique : List String -> List String
unique names =
    List.foldl
        (\name seen ->
            if List.member name seen then
                seen

            else
                seen ++ [ name ]
        )
        []
        names


{-| The same levels with nothing won.
-}
reset : Campaign -> Campaign
reset (Campaign campaign) =
    Campaign { campaign | wonCount = 0, kept = [], bests = Dict.empty }


standingAt : Int -> Int -> Standing
standingAt index wonCount =
    if index < wonCount then
        Won

    else if index == wonCount then
        Open

    else
        Locked


indexOf : Level -> List Level -> Maybe Int
indexOf level given =
    given
        |> List.indexedMap Tuple.pair
        |> List.filter (\( _, candidate ) -> candidate == level)
        |> List.head
        |> Maybe.map Tuple.first
