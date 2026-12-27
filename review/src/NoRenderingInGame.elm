module NoRenderingInGame exposing (rule)

{-| Keeps the simulation pure: forbids `Game` and `Game.*` modules from
importing rendering, browser, HTML/SVG/virtual-DOM, GPU vector-math or
app-wiring modules.

Forbidden import prefixes: `Scene3d`, `WebGL`, `Browser`, `Html`, `Svg`,
`VirtualDom`, `Math` (elm-explorations/linear-algebra, WebGL's vector math),
`Render`, `Main`, and the app's other wiring modules, `LevelInPlay` (holds
board meshes), `FrameReadout` (HUD), `Hud` and `LevelSelect` (the side
panel and the list of levels, split out of `Main` in Phase 10), `ArmoryScreen`, `Session`, `BoardView` and
`Telemetry` (a port). A prefix matches the module itself and every submodule
(`Html` also covers `Html.Events`, `Scene3d` covers `Scene3d.Mesh`, ...).

-}

import Elm.Syntax.Import exposing (Import)
import Elm.Syntax.ModuleName exposing (ModuleName)
import Elm.Syntax.Node as Node exposing (Node)
import Review.Rule as Rule exposing (Rule)


{-| The rule.
-}
rule : Rule
rule =
    Rule.newModuleRuleSchemaUsingContextCreator "NoRenderingInGame" contextCreator
        |> Rule.withImportVisitor importVisitor
        |> Rule.fromModuleRuleSchema


type alias Context =
    { isGameModule : Bool }


contextCreator : Rule.ContextCreator () Context
contextCreator =
    Rule.initContextCreator
        (\moduleName () -> { isGameModule = List.head moduleName == Just "Game" })
        |> Rule.withModuleName


forbiddenPrefixes : List String
forbiddenPrefixes =
    [ "Scene3d", "WebGL", "Browser", "Html", "Svg", "VirtualDom", "Math", "Render", "Main", "LevelInPlay", "FrameReadout", "Hud", "LevelSelect", "ArmoryScreen", "Session", "BoardView", "Telemetry" ]


importVisitor : Node Import -> Context -> ( List (Rule.Error {}), Context )
importVisitor node context =
    let
        importedName : Node ModuleName
        importedName =
            (Node.value node).moduleName
    in
    if context.isGameModule && isForbidden (Node.value importedName) then
        ( [ Rule.error
                { message = "Game modules must not import `" ++ String.join "." (Node.value importedName) ++ "`"
                , details =
                    [ "Game.* is the pure, deterministic simulation. Rendering, browser and HTML code belong in Render.* or Main."
                    , "Move the code that needs this import out of Game.*, and pass plain data across the boundary instead."
                    ]
                }
                (Node.range importedName)
          ]
        , context
        )

    else
        ( [], context )


isForbidden : ModuleName -> Bool
isForbidden moduleName =
    case moduleName of
        first :: _ ->
            List.member first forbiddenPrefixes

        [] ->
            False
