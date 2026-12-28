module LevelInPlay exposing (LevelInPlay, board, game, mapGame, rings, start)

{-| The level being played: the game, and the board and range
ring meshes built for its level. The meshes are expensive, so they are built once, here, and never in
`view`. The two can only be made together and the game can't be swapped for
one on another level, so the board drawn is always the level being played.
-}

import Game exposing (Game)
import Game.Armory exposing (Upgrades)
import Game.Level exposing (Level)
import Random
import Render.Board
import Render.Rings


type LevelInPlay
    = LevelInPlay
        { game : Game
        , board : Render.Board.Meshes
        , rings : Render.Rings.Meshes
        }


{-| A new game on a level with an army that has these upgrades, and its
board.
-}
start : Upgrades -> Level -> Random.Seed -> LevelInPlay
start upgrades level seed =
    LevelInPlay
        { game = Game.initWith upgrades level seed
        , board = Render.Board.meshes level
        , rings = Render.Rings.meshes level
        }


game : LevelInPlay -> Game
game (LevelInPlay play) =
    play.game


board : LevelInPlay -> Render.Board.Meshes
board (LevelInPlay play) =
    play.board


rings : LevelInPlay -> Render.Rings.Meshes
rings (LevelInPlay play) =
    play.rings


{-| Change the game, for example `mapGame Game.startAssault`. A change that
would leave a game on a different level is ignored: the board was built for
this level. (The game's own rules never change its level, so in practice
every change is kept.)
-}
mapGame : (Game -> Game) -> LevelInPlay -> LevelInPlay
mapGame change (LevelInPlay play) =
    let
        changed : Game
        changed =
            change play.game
    in
    if Game.level changed == Game.level play.game then
        LevelInPlay { play | game = changed }

    else
        LevelInPlay play
