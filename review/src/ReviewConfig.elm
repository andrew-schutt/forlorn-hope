module ReviewConfig exposing (config)

{-| Pinned rule set for Forlorn Hope.

This configuration is frozen: do not remove, disable or narrow any rule, and do
not add ignore/suppression entries without the owner's approval.

To add packages that contain rules, run `elm install author/packagename`
inside the `review/` directory (never edit `review/elm.json` by hand).

-}

import NoCatchAllInGame
import NoDebug.Log
import NoDebug.TodoOrToString
import NoExposingEverything
import NoImportingEverything
import NoMissingTypeAnnotation
import NoMissingTypeExpose
import NoPrematureLetComputation
import NoRenderingInGame
import NoUncheckedLevel
import NoUnused.CustomTypeConstructorArgs
import NoUnused.CustomTypeConstructors
import NoUnused.Dependencies
import NoUnused.Exports
import NoUnused.Modules
import NoUnused.Parameters
import NoUnused.Patterns
import NoUnused.Variables
import Review.Rule exposing (Rule)
import Simplify


config : List Rule
config =
    [ -- jfmengels/elm-review-unused
      NoUnused.CustomTypeConstructors.rule []
    , NoUnused.CustomTypeConstructorArgs.rule
    , NoUnused.Dependencies.rule
    , NoUnused.Exports.defaults
        |> NoUnused.Exports.reportUnusedProductionExports
            { isProductionFile = .isInSourceDirectories
            , exceptionsAre = [ NoUnused.Exports.annotatedBy "@test-helper" ]
            }
        |> NoUnused.Exports.toRule
    , NoUnused.Modules.rule
    , NoUnused.Parameters.rule
    , NoUnused.Patterns.rule
    , NoUnused.Variables.rule

    -- jfmengels/elm-review-common
    , NoMissingTypeAnnotation.rule
    , NoMissingTypeExpose.rule
    , NoPrematureLetComputation.rule
    , NoExposingEverything.rule
    , NoImportingEverything.rule []

    -- jfmengels/elm-review-debug
    , NoDebug.Log.rule
    , NoDebug.TodoOrToString.rule

    -- jfmengels/elm-review-simplify
    , Simplify.rule Simplify.defaults

    -- project-specific (added after Step 0 with the owner's approval)
    , NoRenderingInGame.rule

    -- added in Phase 10 with the owner's approval
    , NoCatchAllInGame.rule

    -- added with Game.Levels, so only it can skip a level's checks
    , NoUncheckedLevel.rule
    ]
