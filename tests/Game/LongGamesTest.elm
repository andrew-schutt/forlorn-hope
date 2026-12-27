module Game.LongGamesTest exposing (suite)

{-| A few of the weekly long fuzz run's games, so they can't go stale
between its runs. Only each wave's first 300 ticks are checked: every tick
of one crowded siege takes minutes. The weekly run plays many more (`tools/fuzz`).
-}

import Support.LongGames as LongGames
import Test exposing (Test)


suite : Test
suite =
    LongGames.suite { waves = 1, rich = 1, siege = 1, onlyTicks = Just 300 }
