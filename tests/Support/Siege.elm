module Support.Siege exposing (Army, playOut, playOutWaves, winsOver, winsOverWaves)

{-| Play whole games with a fixed army, for the par-army tests and the
balance report (`tools/balance`).
-}

import Game exposing (Game, Outcome(..), Progress(..), Status(..))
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
    playOutWaves level [ army ] seed


{-| Like `playOut`, with one army per wave: the first is bought while
planning; each later one is bought in the break before its wave (from
the budget left plus the wave's), and that wave is started. A wave the
list has no army for starts with nothing ordered. Each wave runs for at
most 20 000 ticks.
-}
playOutWaves : Level -> List Army -> Random.Seed -> Game
playOutWaves level armies seed =
    let
        fight : List Army -> Game -> Game
        fight left game =
            let
                ( army, later ) =
                    case left of
                        first :: rest ->
                            ( first, rest )

                        [] ->
                            ( [], [] )

                afterWave : Game
                afterWave =
                    army
                        |> List.foldl (\( kind, laneName ) current -> deployTo kind laneName current) game
                        |> Game.startAssault
                        |> runUntilOver 20000
            in
            if Game.status afterWave == BetweenWaves then
                fight later afterWave

            else
                afterWave
    in
    fight armies (Game.init level seed)


{-| On how many of the given seeds the army wins.
-}
winsOver : List Int -> Level -> Army -> Int
winsOver seeds level army =
    winsOverWaves seeds level [ army ]


{-| On how many of the given seeds these armies, one per wave, win.
-}
winsOverWaves : List Int -> Level -> List Army -> Int
winsOverWaves seeds level armies =
    seeds
        |> List.filter (\seed -> Game.status (playOutWaves level armies (Random.initialSeed seed)) == Over Victory)
        |> List.length


deployTo : UnitKind -> String -> Game -> Game
deployTo kind laneName game =
    case List.filter (\lane -> lane.name == laneName) (Level.lanes (Game.level game)) of
        lane :: _ ->
            Game.deploy kind lane game

        [] ->
            game


{-| Run one tick at a time, stopping as soon as the game is over or
stalled, or a break between waves begins.
-}
runUntilOver : Int -> Game -> Game
runUntilOver ticksLeft game =
    case Game.status game of
        Over _ ->
            game

        Planning ->
            game

        BetweenWaves ->
            game

        Assault Stalled ->
            game

        Assault Running ->
            if ticksLeft <= 0 then
                game

            else
                runUntilOver (ticksLeft - 1) (Game.steps 1 game)
