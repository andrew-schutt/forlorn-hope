module Support.Siege exposing (Army, playOut, winsOver)

{-| Play whole games with a fixed army, for the par-army tests and the
balance report (`tools/balance`).
-}

import Game exposing (Game, Outcome(..), Status(..))
import Game.Level as Level exposing (Level)
import Game.Unit exposing (UnitKind)
import Random


{-| Units in the order they are bought, each with the name of its lane.
-}
type alias Army =
    List ( UnitKind, String )


{-| Buy the army while planning (skipping orders the budget can't cover or
whose lane isn't in the level), start the assault, and run it until the game
is over or stalled (every unit gone with money left, so nothing more can
happen without new orders), or for at most 20 000 ticks (about 5.5 minutes
of game time).
-}
playOut : Level -> Army -> Random.Seed -> Game
playOut level army seed =
    army
        |> List.foldl (\( kind, laneName ) game -> deployTo kind laneName game) (Game.init level seed)
        |> Game.startAssault
        |> runUntilOver 20000


{-| On how many of the given seeds the army wins.
-}
winsOver : List Int -> Level -> Army -> Int
winsOver seeds level army =
    seeds
        |> List.filter (\seed -> Game.status (playOut level army (Random.initialSeed seed)) == Over Victory)
        |> List.length


deployTo : UnitKind -> String -> Game -> Game
deployTo kind laneName game =
    case List.filter (\lane -> lane.name == laneName) (Level.lanes (Game.level game)) of
        lane :: _ ->
            Game.deploy kind lane game

        [] ->
            game


{-| Run one tick at a time, stopping as soon as the game is over or stalled.
-}
runUntilOver : Int -> Game -> Game
runUntilOver ticksLeft game =
    case Game.status game of
        Over _ ->
            game

        _ ->
            if ticksLeft <= 0 || Game.isStalled game then
                game

            else
                runUntilOver (ticksLeft - 1) (Game.steps 1 game)
