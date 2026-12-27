module LongFuzzTest exposing (suite)

{-| The weekly long fuzz run's own games (Phase 7, item 3): many of each
kind in `Support.LongGames`, more than the normal check can afford.
`run.sh` copies this file into `tests/` for one run, beside every other
test (which that run plays with `--fuzz 2000`).
-}

import Support.LongGames as LongGames
import Test exposing (Test)


suite : Test
suite =
    LongGames.suite { waves = 300, rich = 10, siege = 20, onlyTicks = Nothing }
