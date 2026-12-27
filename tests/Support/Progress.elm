module Support.Progress exposing (saved, withReached)

{-| Saved progress for tests.
-}

import Dict exposing (Dict)
import Game.Campaign as Campaign


{-| Progress with these levels won and these best results, no goal recorded
as reached and an untrained army: what a save from before Phase 12 holds.
-}
saved : List String -> Dict String Campaign.Best -> Campaign.Progress
saved names bests =
    let
        fresh : Campaign.Progress
        fresh =
            Campaign.freshProgress
    in
    { fresh | won = names, bests = bests }


{-| The same progress with these goals recorded as reached.
-}
withReached : Dict String Campaign.GoalsReached -> Campaign.Progress -> Campaign.Progress
withReached reached progress =
    { progress | reached = reached }
