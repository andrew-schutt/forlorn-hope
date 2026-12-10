module Game.Campaign exposing (Campaign, Standing(..), levels, next, recordWin, standing, start)

{-| The campaign: levels played in order. The first level is open; winning a
level opens the next one. Progress lives only as long as the page (the
owner chose not to save it; see DECISIONS.md).

Levels are told apart by equality, so a campaign's levels must all differ
(the built-in ones have distinct names, which a test checks).

-}

import Game.Level exposing (Level)


{-| The levels in order, and how many of them have been won. Because levels
are won strictly in order, the won levels are always the first `wonCount`,
so "level 3 won while level 2 is locked" can't be represented.
-}
type Campaign
    = Campaign
        { levels : List Level
        , wonCount : Int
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


{-| A new campaign over these levels, with nothing won.
-}
start : List Level -> Campaign
start given =
    Campaign { levels = given, wonCount = 0 }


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
        Campaign { campaign | wonCount = campaign.wonCount + 1 }

    else
        Campaign campaign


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
