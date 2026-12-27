module Game.Campaign exposing (Best, Campaign, GoalsReached, Progress, Renown, Standing(..), best, canPlay, canTrain, canTrainMore, freshProgress, giveUp, goalsReached, knownKinds, levels, next, paid, progress, recordBest, recordWin, renown, reset, restore, standing, start, train, upgrades, wonNames)

{-| The campaign: levels played in order. The first level is open; winning a
level opens the next one. Progress is saved between visits as the won
levels' names, each won level's best result and goals reached, and the
army's upgrades (`progress`, `restore`; Phases 9, 11 and 12).

A won level pays renown: 1 for the win and 1 for each of its two goals
(`Level.goals`) reached in any victory. Renown is worked out from those, never
stored, so it can't be paid twice, and nothing the player does lowers it.
It is spent on upgrades (`Game.Armory`), and giving one up returns all of
it.

Levels are told apart by equality. `start` keeps only the first copy of a
level listed twice, so every level in a campaign can be told apart and the
campaign can always be finished.

-}

import Dict exposing (Dict)
import Game.Armory as Armory exposing (Choice, Step, Upgrades)
import Game.Level as Level exposing (Level)
import Game.Unit as Unit exposing (UnitKind)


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

`reached` holds the goals reached on won levels by name, kept ones included.
It is kept beside `bests`, not read from them, so raising a level's goals in
a later version takes no renown away.

`upgrades` never cost more than the renown earned.

-}
type Campaign
    = Campaign
        { levels : List Level
        , wonCount : Int
        , kept : List String
        , bests : Dict String Best
        , reached : Dict String GoalsReached
        , upgrades : Upgrades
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


{-| Which of a won level's goals have been reached, in any victory.
-}
type alias GoalsReached =
    { budgetLeft : Bool
    , survivors : Bool
    }


{-| Renown earned in all, and what is left of it to spend.
-}
type alias Renown =
    { earned : Int
    , left : Int
    }


{-| What is saved between visits: the won levels' names (`wonNames`), the
best results and goals reached of those that have them, and the army's
upgrades.
-}
type alias Progress =
    { won : List String
    , bests : Dict String Best
    , reached : Dict String GoalsReached
    , upgrades : Upgrades
    }


{-| The progress of a player who has won nothing.
-}
freshProgress : Progress
freshProgress =
    { won = [], bests = Dict.empty, reached = Dict.empty, upgrades = Armory.untrained }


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
        , reached = Dict.empty
        , upgrades = Armory.untrained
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
best so far, and each goal it reaches stays reached. Only a won level has a best, so for any other this changes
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
                , reached = Dict.insert (Level.name level) (reachedWith result level (reachedOn (Level.name level) campaign.reached)) campaign.reached
            }

    else
        Campaign campaign


{-| The goals already reached, and those this result reaches.
-}
reachedWith : Best -> Level -> GoalsReached -> GoalsReached
reachedWith result level already =
    { budgetLeft = already.budgetLeft || result.budgetLeft >= (Level.goals level).budgetLeft
    , survivors = already.survivors || result.survivors >= (Level.goals level).survivors
    }


reachedOn : String -> Dict String GoalsReached -> GoalsReached
reachedOn name reached =
    Dict.get name reached |> Maybe.withDefault { budgetLeft = False, survivors = False }


{-| The goals reached on a level: none until it is won.
-}
goalsReached : Level -> Campaign -> GoalsReached
goalsReached level (Campaign campaign) =
    if standing level (Campaign campaign) == Just Won then
        reachedOn (Level.name level) campaign.reached

    else
        reachedOn (Level.name level) Dict.empty



-- RENOWN AND TRAINING


{-| The renown the campaign has paid: for each level won, 1 for the win and 1
for each goal reached. Saved wins that don't count yet (`kept`) pay too, so
adding a level to the campaign takes nothing away.
-}
renown : Campaign -> Renown
renown (Campaign campaign) =
    let
        earned : Int
        earned =
            List.sum (List.map (\name -> paidFor (reachedOn name campaign.reached)) (wonNames (Campaign campaign)))
    in
    { earned = earned, left = earned - Armory.cost campaign.upgrades }


{-| The renown this level has paid, of the 3 it can.
-}
paid : Level -> Campaign -> Int
paid level campaign =
    if standing level campaign == Just Won then
        paidFor (goalsReached level campaign)

    else
        0


{-| What a win with these goals reached has paid.
-}
paidFor : GoalsReached -> Int
paidFor goals =
    1 + List.length (List.filter identity [ goals.budgetLeft, goals.survivors ])


{-| What the army is trained in.
-}
upgrades : Campaign -> Upgrades
upgrades (Campaign campaign) =
    campaign.upgrades


{-| The unit kinds the player has met: those offered on any level they may
play, and any already trained, so that training is always there to be given up
(a level added in a later version can lock the levels a kind came from). Only
these can be trained.
-}
knownKinds : Campaign -> List UnitKind
knownKinds campaign =
    let
        offered : List UnitKind
        offered =
            levels campaign
                |> List.filter (\( _, given ) -> given /= Locked)
                |> List.concatMap (Tuple.first >> Level.units)
    in
    List.filter (\kind -> List.member kind offered || Armory.training kind (upgrades campaign) /= Armory.Untrained) Unit.all


{-| Whether `train` would change anything: the kind is known, the choice
isn't made already, a second step has its first, and there is renown for it.
-}
canTrain : UnitKind -> Step -> Choice -> Campaign -> Bool
canTrain kind step choice campaign =
    let
        now : Upgrades
        now =
            upgrades campaign

        wanted : Upgrades
        wanted =
            Armory.choose kind step choice now
    in
    List.member kind (knownKinds campaign)
        && (wanted /= now)
        && (Armory.cost wanted <= (renown campaign).earned)


{-| Whether some step not taken yet can be paid for, so a visit to the armory
is worth it.
-}
canTrainMore : Campaign -> Bool
canTrainMore campaign =
    let
        nextStep : UnitKind -> Maybe Step
        nextStep kind =
            case Armory.training kind (upgrades campaign) of
                Armory.Untrained ->
                    Just Armory.First

                Armory.OneStep _ ->
                    Just Armory.Second

                Armory.TwoSteps _ _ ->
                    Nothing
    in
    knownKinds campaign
        |> List.filterMap (\kind -> Maybe.map (\step -> canTrain kind step Armory.Former campaign) (nextStep kind))
        |> List.any identity


{-| Choose an upgrade for a step, or swap the one chosen before, which costs
nothing more. Does nothing when `canTrain` says no.
-}
train : UnitKind -> Step -> Choice -> Campaign -> Campaign
train kind step choice (Campaign campaign) =
    if canTrain kind step choice (Campaign campaign) then
        withUpgrades (Armory.choose kind step choice campaign.upgrades) (Campaign campaign)

    else
        Campaign campaign


{-| Give a step up (and the second with the first); its renown comes back.
-}
giveUp : UnitKind -> Step -> Campaign -> Campaign
giveUp kind step (Campaign campaign) =
    withUpgrades (Armory.undo kind step campaign.upgrades) (Campaign campaign)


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
    { won = wonNames (Campaign campaign), bests = campaign.bests, reached = campaign.reached, upgrades = campaign.upgrades }


{-| The campaign with the levels this progress says were won. Levels are won in
order, so only the levels before the first one not named count; their
order doesn't matter. The other names are kept, not dropped (see
`Campaign`), so they are saved again and count once the levels before them
are won. Best results and goals reached are kept for every name won, and for
no other. A goal a saved best already meets counts as reached, so a save
from before Phase 12 earns its renown. Upgrades that cost more than the
renown earned (a changed price, or a save edited by hand) are all given
up, for the player to choose again. What was won before is replaced.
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

        bests : Dict String Best
        bests =
            Dict.filter (\name _ -> List.member name names) saved.bests

        withGoalsOf : Level -> Dict String GoalsReached -> Dict String GoalsReached
        withGoalsOf level reached =
            case Dict.get (Level.name level) bests of
                Just result ->
                    Dict.insert (Level.name level) (reachedWith result level (reachedOn (Level.name level) reached)) reached

                Nothing ->
                    reached

        restored : Campaign
        restored =
            Campaign
                { campaign
                    | wonCount = counted
                    , kept = unique (List.filter (\name -> not (List.member name countedNames)) names)
                    , bests = bests
                    , reached = List.foldl withGoalsOf (Dict.filter (\name _ -> List.member name names) saved.reached) campaign.levels
                    , upgrades = saved.upgrades
                }
    in
    if (renown restored).left < 0 then
        withUpgrades Armory.untrained restored

    else
        restored


withUpgrades : Upgrades -> Campaign -> Campaign
withUpgrades given (Campaign campaign) =
    Campaign { campaign | upgrades = given }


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


{-| The same levels with nothing won, and an untrained army.
-}
reset : Campaign -> Campaign
reset (Campaign campaign) =
    Campaign { campaign | wonCount = 0, kept = [], bests = Dict.empty, reached = Dict.empty, upgrades = Armory.untrained }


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
