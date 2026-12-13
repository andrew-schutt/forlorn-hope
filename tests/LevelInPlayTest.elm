module LevelInPlayTest exposing (suite)

import Expect
import Game
import Game.Level as Level exposing (Level)
import LevelInPlay
import Random
import Render.Board
import Test exposing (Test)


suite : Test
suite =
    Test.describe "LevelInPlay: a game and the board drawn for it, always the same level"
        [ fixturesAccepted
        , Test.test "starting a level builds that level's board, not the default one" <|
            \_ ->
                let
                    play : LevelInPlay.LevelInPlay
                    play =
                        LevelInPlay.start otherLevel (Random.initialSeed 4)
                in
                ( ( Game.level (LevelInPlay.game play), Render.Board.builtFor (LevelInPlay.board play) ), Level.size otherLevel )
                    |> Expect.equal ( ( otherLevel, otherLevel ), { columns = 17, rows = 11 } )
        , Test.test "a change to the game on the same level is kept" <|
            \_ ->
                LevelInPlay.start Level.level (Random.initialSeed 4)
                    |> LevelInPlay.mapGame Game.startAssault
                    |> LevelInPlay.game
                    |> Game.status
                    |> Expect.equal Game.Assault
        , Test.test "a change that would swap in a game on another level is ignored, so the board always matches" <|
            \_ ->
                let
                    play : LevelInPlay.LevelInPlay
                    play =
                        LevelInPlay.start Level.level (Random.initialSeed 4)
                in
                play
                    |> LevelInPlay.mapGame (\_ -> Game.init otherLevel (Random.initialSeed 4))
                    |> Expect.equal play
        ]


{-| The default level on a bigger board (17 x 11), so its board meshes
differ from the default level's. If the definition were ever rejected, this
falls back to the default level and the tests above fail.
-}
otherLevel : Level
otherLevel =
    let
        base : Level.Definition
        base =
            Level.definition Level.level
    in
    Level.fromDefinition { base | size = { columns = 17, rows = 11 } }
        |> Result.withDefault Level.level


{-| Every fixture level built here was accepted by `Level.fromDefinition`.
A rejected one falls back to a shipped level (`Result.withDefault`), and
the tests using it could then pass for the wrong reason (Phase 8 review).
An accepted fixture always differs from its fallback, because it changes
something.
-}
fixturesAccepted : Test
fixturesAccepted =
    Test.test "every fixture level here was accepted (none fell back to the level it was built from)" <|
        \_ ->
            [ ( "otherLevel", otherLevel /= Level.level )
            ]
                |> List.filter (Tuple.second >> not)
                |> List.map Tuple.first
                |> Expect.equal []
