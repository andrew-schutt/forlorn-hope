module UnitChoice exposing (UnitChoice, forLevel, select, selected)

{-| Which of a level's units the deploy buttons send. The selection is
always one the level offers: a `UnitChoice` is the level's units split
around the selected one (those before it, it, those after it), and can only
be made from a level, so a unit the level doesn't offer can't be selected.
-}

import Game.Level as Level exposing (Level)
import Game.Unit exposing (UnitKind)


type UnitChoice
    = UnitChoice
        { before : List UnitKind
        , selected : UnitKind
        , after : List UnitKind
        }


{-| The level's units with its first selected, as on a fresh level.
-}
forLevel : Level -> UnitChoice
forLevel level =
    UnitChoice
        { before = []
        , selected = Level.firstUnit level
        , after = List.drop 1 (Level.units level)
        }


selected : UnitChoice -> UnitKind
selected (UnitChoice choice) =
    choice.selected


{-| Select this kind if the level offers it; otherwise keep the selection.
-}
select : UnitKind -> UnitChoice -> UnitChoice
select kind (UnitChoice choice) =
    let
        offered : List UnitKind
        offered =
            choice.before ++ choice.selected :: choice.after
    in
    case splitAt kind offered of
        Just split ->
            UnitChoice split

        Nothing ->
            UnitChoice choice


{-| The list split around the first `kind` in it, if it is there.
-}
splitAt : UnitKind -> List UnitKind -> Maybe { before : List UnitKind, selected : UnitKind, after : List UnitKind }
splitAt kind kinds =
    case kinds of
        [] ->
            Nothing

        first :: rest ->
            if first == kind then
                Just { before = [], selected = first, after = rest }

            else
                splitAt kind rest
                    |> Maybe.map (\split -> { split | before = first :: split.before })
