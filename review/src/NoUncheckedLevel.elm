module NoUncheckedLevel exposing (rule)

{-| Keeps `Level.builtIn`, which makes a level without checking it, to
`Game.Levels`. Everywhere else a level comes from `Level.fromDefinition`, so
a `Level` can be trusted. Tests are covered too.
-}

import Elm.Syntax.Expression exposing (Expression(..))
import Elm.Syntax.Node as Node exposing (Node)
import Review.ModuleNameLookupTable as ModuleNameLookupTable exposing (ModuleNameLookupTable)
import Review.Rule as Rule exposing (Rule)


{-| The rule.
-}
rule : Rule
rule =
    Rule.newModuleRuleSchemaUsingContextCreator "NoUncheckedLevel" contextCreator
        |> Rule.withExpressionEnterVisitor expressionVisitor
        |> Rule.fromModuleRuleSchema


type alias Context =
    { lookupTable : ModuleNameLookupTable
    , mayUseIt : Bool
    }


contextCreator : Rule.ContextCreator () Context
contextCreator =
    Rule.initContextCreator
        (\lookupTable moduleName () -> { lookupTable = lookupTable, mayUseIt = moduleName == [ "Game", "Levels" ] })
        |> Rule.withModuleNameLookupTable
        |> Rule.withModuleName


expressionVisitor : Node Expression -> Context -> ( List (Rule.Error {}), Context )
expressionVisitor node context =
    case Node.value node of
        FunctionOrValue _ "builtIn" ->
            if not context.mayUseIt && ModuleNameLookupTable.moduleNameFor context.lookupTable node == Just [ "Game", "Level" ] then
                ( [ error node ], context )

            else
                ( [], context )

        _ ->
            ( [], context )


error : Node Expression -> Rule.Error {}
error node =
    Rule.error
        { message = "Only `Game.Levels` may use `Level.builtIn`"
        , details =
            [ "It makes a level without checking it. The levels in `Game.Levels` are checked by a test instead."
            , "Use `Level.fromDefinition`, which returns the problems if the layout breaks a rule."
            ]
        }
        (Node.range node)
