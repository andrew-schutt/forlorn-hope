module LevelInPlayTest exposing (suite)

import Expect
import Game
import Game.Armory as Armory
import Game.Level as Level
import Game.Levels as Levels
import LevelInPlay
import Random
import Render.Board
import Support.Fixtures as Fixtures
import Test exposing (Test)


suite : Test
suite =
    Test.describe "LevelInPlay: a game and the board drawn for it, always the same level"
        [ fixturesAccepted
        , Test.test "starting a level builds that level's board, not the default one" <|
            \_ ->
                Fixtures.build otherLevelDefinition <|
                    \otherLevel ->
                        let
                            play : LevelInPlay.LevelInPlay
                            play =
                                LevelInPlay.start Armory.untrained otherLevel (Random.initialSeed 4)
                        in
                        ( ( Game.level (LevelInPlay.game play), Render.Board.builtFor (LevelInPlay.board play) ), Level.size otherLevel )
                            |> Expect.equal ( ( otherLevel, otherLevel ), { columns = 17, rows = 11 } )
        , Test.test "a change to the game on the same level is kept" <|
            \_ ->
                LevelInPlay.start Armory.untrained Levels.twoRoads (Random.initialSeed 4)
                    |> LevelInPlay.mapGame Game.startAssault
                    |> LevelInPlay.game
                    |> Game.status
                    |> Expect.equal (Game.Assault Game.Stalled)
        , Test.test "a change that would swap in a game on another level is ignored, so the board always matches" <|
            \_ ->
                Fixtures.build otherLevelDefinition <|
                    \otherLevel ->
                        let
                            play : LevelInPlay.LevelInPlay
                            play =
                                LevelInPlay.start Armory.untrained Levels.twoRoads (Random.initialSeed 4)
                        in
                        play
                            |> LevelInPlay.mapGame (\_ -> Game.init otherLevel (Random.initialSeed 4))
                            |> Expect.equal play
        ]


{-| The default level on a bigger board (17 x 11), so its board meshes
differ from the default level's. If the definition were ever rejected, this
falls back to the default level and the tests above fail.
-}
otherLevelDefinition : Level.Definition
otherLevelDefinition =
    let
        base : Level.Definition
        base =
            Level.definition Levels.twoRoads
    in
    { base | size = { columns = 17, rows = 11 } }


{-| Every fixture level here is accepted by `Level.fromDefinition`. Each
test builds its level with `Support.Fixtures.build`, which fails the test on
a rejected definition; this names the fixture on its own.
-}
fixturesAccepted : Test
fixturesAccepted =
    Test.test "every fixture level here is accepted" <|
        \_ -> Fixtures.accepted [ otherLevelDefinition ]
