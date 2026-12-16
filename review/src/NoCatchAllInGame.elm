module NoCatchAllInGame exposing (rule)

{-| Forbids catch-all case branches in `Game` and `Game.*` modules: a
branch whose pattern matches anything (`_`, a plain name such as `other`,
a record pattern, or a tuple, parentheses or `as` made only of those).

A catch-all hides new cases: add a case to a custom type and the compiler
won't point at the code that should handle it. Naming every case makes a
new one a compile error until it is handled. The owner chose this rule in
Phase 10, after the groundwork removed the last catch-alls by hand.

It covers the game's source (`src/`), not the tests, whose modules are
also named `Game.*` (`Game.SapperTest`): a test may take whatever it gets.

A case with a single branch is allowed: it only takes a value apart
(`case pair of ( first, _ ) -> first`).

-}

import Elm.Syntax.Expression exposing (Expression(..))
import Elm.Syntax.Node as Node exposing (Node)
import Elm.Syntax.Pattern exposing (Pattern(..))
import Review.Rule as Rule exposing (Rule)


{-| The rule.
-}
rule : Rule
rule =
    Rule.newModuleRuleSchemaUsingContextCreator "NoCatchAllInGame" contextCreator
        |> Rule.withExpressionEnterVisitor expressionVisitor
        |> Rule.fromModuleRuleSchema


type alias Context =
    { isGameModule : Bool }


contextCreator : Rule.ContextCreator () Context
contextCreator =
    Rule.initContextCreator
        (\moduleName isInSource () -> { isGameModule = isInSource && List.head moduleName == Just "Game" })
        |> Rule.withModuleName
        |> Rule.withIsInSourceDirectories


expressionVisitor : Node Expression -> Context -> ( List (Rule.Error {}), Context )
expressionVisitor node context =
    case Node.value node of
        CaseExpression { cases } ->
            if context.isGameModule && List.length cases > 1 then
                ( cases
                    |> List.map Tuple.first
                    |> List.filter (Node.value >> matchesAnything)
                    |> List.map error
                , context
                )

            else
                ( [], context )

        _ ->
            ( [], context )


matchesAnything : Pattern -> Bool
matchesAnything pattern =
    case pattern of
        AllPattern ->
            True

        VarPattern _ ->
            True

        RecordPattern _ ->
            True

        TuplePattern parts ->
            List.all (Node.value >> matchesAnything) parts

        ParenthesizedPattern inner ->
            matchesAnything (Node.value inner)

        AsPattern inner _ ->
            matchesAnything (Node.value inner)

        UnitPattern ->
            False

        CharPattern _ ->
            False

        StringPattern _ ->
            False

        IntPattern _ ->
            False

        HexPattern _ ->
            False

        FloatPattern _ ->
            False

        UnConsPattern _ _ ->
            False

        ListPattern _ ->
            False

        NamedPattern _ _ ->
            False


error : Node Pattern -> Rule.Error {}
error pattern =
    Rule.error
        { message = "Game modules must not use a catch-all case branch"
        , details =
            [ "A branch that matches anything hides new cases: add a case to a custom type and the compiler won't point here."
            , "Name every case instead, so a new one is a compile error until it is handled. (The owner chose this in Phase 10.)"
            ]
        }
        (Node.range pattern)
