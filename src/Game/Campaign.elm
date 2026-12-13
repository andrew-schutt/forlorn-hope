module Game.Campaign exposing (Campaign, Standing(..), canPlay, levels, next, recordWin, reset, restore, standing, start, wonNames)

{-| The campaign: levels played in order. The first level is open; winning a
level opens the next one. Progress is saved between visits as the won
levels' names (`wonNames`, `restore`; Phase 9).

Levels are told apart by equality. `start` keeps only the first copy of a
level listed twice, so every level in a campaign can be told apart and the
campaign can always be finished.

-}

import Game.Level as Level exposing (Level)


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
        Campaign { campaign | wonCount = campaign.wonCount + 1 }

    else
        Campaign campaign


{-| The names of the won levels, in campaign order: what is saved.
-}
wonNames : Campaign -> List String
wonNames (Campaign campaign) =
    List.take campaign.wonCount campaign.levels |> List.map Level.name


{-| The campaign with the levels these names say were won. Levels are won in
order, so only the levels before the first one not named count; names of
levels not in the campaign are ignored, and their order doesn't matter.
What was won before is replaced.
-}
restore : List String -> Campaign -> Campaign
restore names (Campaign campaign) =
    let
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
    in
    Campaign { campaign | wonCount = wonInOrder campaign.levels }


{-| The same levels with nothing won.
-}
reset : Campaign -> Campaign
reset (Campaign campaign) =
    Campaign { campaign | wonCount = 0 }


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
