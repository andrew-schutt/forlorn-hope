module Support.Armory exposing (everyTraining, trainedIn, upgradesFuzzer)

{-| Trained armies for tests.
-}

import Fuzz exposing (Fuzzer)
import Game.Armory as Armory exposing (Choice(..), Training(..), Upgrades)
import Game.Unit as Unit exposing (UnitKind)


{-| Every way one kind can be trained, from not at all to both steps.
-}
everyTraining : List Training
everyTraining =
    [ Untrained
    , OneStep Former
    , OneStep Latter
    , TwoSteps Former Former
    , TwoSteps Former Latter
    , TwoSteps Latter Former
    , TwoSteps Latter Latter
    ]


{-| An army with only this kind trained.
-}
trainedIn : UnitKind -> Training -> Upgrades
trainedIn kind training =
    Armory.withTraining kind training Armory.untrained


{-| Every kind trained any way.
-}
upgradesFuzzer : Fuzzer Upgrades
upgradesFuzzer =
    Fuzz.listOfLength (List.length Unit.all) (Fuzz.oneOfValues everyTraining)
        |> Fuzz.map (List.map2 Tuple.pair Unit.all >> List.foldl (\( kind, training ) -> Armory.withTraining kind training) Armory.untrained)
