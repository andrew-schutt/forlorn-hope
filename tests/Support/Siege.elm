module Support.Siege exposing (Army, Commanding(..), leavingForRallies, playOut, playOutMarking, playOutTrained, playOutWaves, winsOver, winsOverSendingAfterTheGate, winsOverWaves, winsOverWavesWith)

{-| Play whole games with a fixed army, for the par-army tests and the
balance report (`tools/balance`).
-}

import Game exposing (Game, Outcome(..), Progress(..), Status(..))
import Game.Armory as Armory exposing (Upgrades)
import Game.Battle as Battle
import Game.Board as Board exposing (Tile)
import Game.Command as Command
import Game.Lane as Lane
import Game.Level as Level exposing (Level)
import Game.Unit as Unit exposing (UnitKind)
import Length
import Point2d
import Quantity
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


{-| How the commander plays during an assault.

  - `NoCommands`: only the army; the level's commands are never used.
  - `RallyTheCrowd`: whenever a command the level offers can be used,
    use it on the tile under the unit with the most others within the
    command's reach (ties: the unit furthest along). A greedy player
    who rallies as often as the money and the cooldown allow.

-}
type Commanding
    = NoCommands
    | RallyTheCrowd


{-| Like `playOut`, with one army per wave: the first is bought while
planning; each later one is bought in the break before its wave (from
the budget left plus the wave's), and that wave is started. A wave the
list has no army for starts with nothing ordered. Each wave runs for at
most 20 000 ticks.
-}
playOutWaves : Level -> List Army -> Random.Seed -> Game
playOutWaves =
    playOutWavesWith NoCommands


{-| `playOutWaves`, with the commander playing as `commanding` says.
-}
playOutWavesWith : Commanding -> Level -> List Army -> Random.Seed -> Game
playOutWavesWith commanding =
    playOutAs commanding Armory.untrained


{-| `playOutWaves`, with an army that has these upgrades.
-}
playOutTrained : Upgrades -> Level -> List Army -> Random.Seed -> Game
playOutTrained =
    playOutAs NoCommands


playOutAs : Commanding -> Upgrades -> Level -> List Army -> Random.Seed -> Game
playOutAs commanding upgrades level armies seed =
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
                        |> runUntilOver commanding 20000
            in
            if Game.status afterWave == BetweenWaves then
                fight later afterWave

            else
                afterWave
    in
    fight armies (Game.initWith upgrades level seed)


{-| On how many of the given seeds the army wins.
-}
winsOver : List Int -> Level -> Army -> Int
winsOver seeds level army =
    winsOverWaves seeds level [ army ]


{-| On how many of the given seeds these armies, one per wave, win.
-}
winsOverWaves : List Int -> Level -> List Army -> Int
winsOverWaves =
    winsOverWavesWith NoCommands


{-| On how many of the given seeds the level is won by a player who sends
`first`, waits until a gate has fallen (or `first` is spent), waits this many
seconds more, and then sends `second`.
-}
winsOverSendingAfterTheGate : List Int -> Level -> Army -> Int -> Army -> Int
winsOverSendingAfterTheGate seeds level first seconds second =
    let
        send : Army -> Game -> Game
        send army game =
            List.foldl (\( kind, laneName ) current -> deployTo kind laneName current) game army

        untilTheGateFalls : Int -> Game -> Game
        untilTheGateFalls ticksLeft game =
            if ticksLeft <= 0 || List.length (Game.gates game) < List.length (Level.gates level) || Game.status game /= Assault Running then
                game

            else
                untilTheGateFalls (ticksLeft - 1) (Game.steps 1 game)
    in
    seeds
        |> List.filter
            (\seed ->
                Game.init level (Random.initialSeed seed)
                    |> send first
                    |> Game.startAssault
                    |> untilTheGateFalls 20000
                    |> Game.steps (seconds * 60)
                    |> send second
                    |> runUntilOver NoCommands 20000
                    |> Game.status
                    |> (==) (Over Victory)
            )
        |> List.length


winsOverWavesWith : Commanding -> List Int -> Level -> List Army -> Int
winsOverWavesWith commanding seeds level armies =
    seeds
        |> List.filter (\seed -> Game.status (playOutWavesWith commanding level armies (Random.initialSeed seed)) == Over Victory)
        |> List.length


{-| The army with units dropped from the end until what it leaves of
`budget` pays for `count` rallies (as it is, if it already does).
-}
leavingForRallies : Int -> Int -> Army -> Army
leavingForRallies count budget army =
    let
        cost : Army -> Int
        cost =
            List.map (\( kind, _ ) -> (Unit.stats kind).cost) >> List.sum

        rallies : Int
        rallies =
            count * (Command.stats Command.Rally).cost
    in
    if budget - cost army >= rallies || List.isEmpty army then
        army

    else
        leavingForRallies count budget (List.take (List.length army - 1) army)


{-| Use every command the level offers that can be used now, on the
tile under the biggest crowd.
-}
command : Commanding -> Game -> Game
command commanding game =
    case commanding of
        NoCommands ->
            game

        RallyTheCrowd ->
            Level.commands (Game.level game)
                |> List.filter (\given -> Game.canCommand given game)
                |> List.foldl
                    (\given current ->
                        case crowdTile given current of
                            Just tile ->
                                Game.command given tile current

                            Nothing ->
                                current
                    )
                    game


crowdTile : Command.Command -> Game -> Maybe Board.Tile
crowdTile given game =
    let
        reach : Length.Length
        reach =
            case (Command.stats given).effect of
                Command.Hasten hasten ->
                    hasten.radius

        units : List Battle.Unit
        units =
            Game.units game

        crowd : Battle.Unit -> ( Int, Float )
        crowd unit =
            ( units |> List.filter (\other -> Point2d.distanceFrom (Battle.unitPosition unit) (Battle.unitPosition other) |> Quantity.lessThanOrEqualTo reach) |> List.length
            , Length.inMeters unit.progress
            )
    in
    units
        |> List.map (\unit -> ( crowd unit, unit ))
        |> List.sortWith (\( a, _ ) ( b, _ ) -> compare b a)
        |> List.head
        |> Maybe.andThen (\( _, unit ) -> Board.tileAt (Level.size (Game.level game)) (Battle.unitPosition unit))


deployTo : UnitKind -> String -> Game -> Game
deployTo kind laneName game =
    case List.filter (\lane -> Lane.name lane == laneName) (Level.lanes (Game.level game)) of
        lane :: _ ->
            Game.deploy kind lane game

        [] ->
            game


{-| Run one tick at a time, stopping as soon as the game is over or
stalled, or a break between waves begins.
-}
runUntilOver : Commanding -> Int -> Game -> Game
runUntilOver commanding ticksLeft game =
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
                runUntilOver commanding (ticksLeft - 1) (Game.steps 1 (command commanding game))


{-| `playOutTrained` with one army, and these towers marked for the sappers,
in turn: the first at once, each next one when the one before has fallen.
-}
playOutMarking : List Tile -> Upgrades -> Level -> Army -> Random.Seed -> Game
playOutMarking tiles upgrades level army seed =
    let
        mark : List Tile -> Game -> ( List Tile, Game )
        mark left game =
            case ( Game.markedTower game, left ) of
                ( Nothing, next :: rest ) ->
                    ( rest, Game.markTower next game )

                _ ->
                    ( left, game )

        run : Int -> ( List Tile, Game ) -> Game
        run ticksLeft ( left, game ) =
            if ticksLeft <= 0 || Game.status game /= Assault Running then
                game

            else
                run (ticksLeft - 1) (mark left (Game.steps 1 game))
    in
    Game.initWith upgrades level seed
        |> (\game -> List.foldl (\( kind, laneName ) current -> deployTo kind laneName current) game army)
        |> mark tiles
        |> Tuple.mapSecond Game.startAssault
        |> run 20000
