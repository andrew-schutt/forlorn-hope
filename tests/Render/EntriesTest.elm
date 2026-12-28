module Render.EntriesTest exposing (suite)

{-| Where held units and banners are drawn (`Render.Entries`): outside the
board, on the rim of ground around it, on every road of every level.
-}

import Expect
import Game.Lane as Lane exposing (Lane)
import Game.Level as Level exposing (Level)
import Game.Levels as Levels
import Game.World exposing (WorldCoordinates)
import Length exposing (Meters)
import Point2d exposing (Point2d)
import Render.Entries as Entries
import Test exposing (Test)


suite : Test
suite =
    Test.describe "drawing the entries"
        [ Test.test "held units stand outside the board, on the rim around it" <|
            \_ ->
                everyLane
                    |> List.concatMap (\( level, lane ) -> List.map (.at >> misplaced level) (Entries.places lane))
                    |> List.filterMap identity
                    |> Expect.equal []
        , Test.test "so do the banners" <|
            \_ ->
                everyLane
                    |> List.filterMap (\( level, lane ) -> misplaced level (Entries.banner lane))
                    |> Expect.equal []
        , Test.test "no two places are closer than 15 cm, and the banner stands clear of them all" <|
            \_ ->
                everyLane
                    |> List.concatMap (\( _, lane ) -> tooClose (Entries.banner lane :: List.map .at (Entries.places lane)))
                    |> Expect.equal []
        , Test.test "the first to go in stands in the middle of the front rank, just outside the road's first tile" <|
            \_ ->
                Entries.places (Level.firstLane Levels.approach)
                    |> List.head
                    |> Maybe.map (.at >> Point2d.distanceFrom (Lane.pointAt (Level.firstLane Levels.approach) (Length.meters 0)) >> Length.inMeters)
                    |> Maybe.withDefault 0
                    |> Expect.within (Expect.Absolute 0.001) 0.58
        ]


everyLane : List ( Level, Lane )
everyLane =
    List.concatMap (\level -> List.map (Tuple.pair level) (Level.lanes level)) Levels.all


{-| The point, if it is on the board or beyond its half-meter rim.
-}
misplaced : Level -> Point2d Meters WorldCoordinates -> Maybe ( String, { x : Float, y : Float } )
misplaced level at =
    let
        { x, y } =
            Point2d.toMeters at

        within : Float -> Bool
        within margin =
            x >= -margin && y >= -margin && x <= toFloat (Level.size level).columns + margin && y <= toFloat (Level.size level).rows + margin
    in
    if within 0 || not (within 0.5) then
        Just ( Level.name level, { x = x, y = y } )

    else
        Nothing


tooClose : List (Point2d Meters WorldCoordinates) -> List Float
tooClose points =
    case points of
        first :: rest ->
            List.filter (\d -> d < 0.15) (List.map (Point2d.distanceFrom first >> Length.inMeters) rest) ++ tooClose rest

        [] ->
            []
