module Render.UnitsTest exposing (suite)

import Angle
import Color exposing (Color)
import Direction2d
import Expect
import Game
import Game.Lane as Lane
import Game.Level as Level
import Game.Levels as Levels
import Game.Unit as Unit
import Length
import Random
import Render.Board
import Render.Units
import Test exposing (Test)


suite : Test
suite =
    Test.describe "Render.Units (units you can tell apart: Phase 8)"
        [ Test.describe "colors, checked for colour-blind players (Machado 2009 simulation, CIELAB distance)"
            (List.map colorTest visions)
        , Test.test "no two kinds have the same outline: each differs from every other by at least 5 cm in length, width or height" <|
            \_ ->
                pairs Unit.all
                    |> List.filter
                        (\( a, b ) ->
                            let
                                oa : { length : Float, width : Float, height : Float }
                                oa =
                                    Render.Units.outline a

                                ob : { length : Float, width : Float, height : Float }
                                ob =
                                    Render.Units.outline b
                            in
                            List.all (\d -> d < 0.05) [ abs (oa.length - ob.length), abs (oa.width - ob.width), abs (oa.height - ob.height) ]
                        )
                    |> List.map (\( a, b ) -> (Unit.stats a).name ++ " / " ++ (Unit.stats b).name)
                    |> Expect.equal []
        , Test.test "a unit is drawn as tall as its outline, so its health bar clears it" <|
            \_ ->
                Unit.all
                    |> List.filter (\kind -> Render.Units.height kind /= (Render.Units.outline kind).height)
                    |> Expect.equal []
        , Test.test "a unit faces the way its lane runs, on every leg" <|
            \_ ->
                -- The Long lane starts 3 tiles east, 2 south, 4 east, 2 north;
                -- The Reserve's East road goes 3 west, 4 north, 3 west, 2 south.
                [ ( Levels.longWay, "Long", [ 1.5, 4, 7, 10 ] ), ( Levels.theReserve, "East", [ 1.5, 5, 8.5, 11 ] ) ]
                    |> List.map (\( level, road, places ) -> List.concatMap (facingAt level road) places)
                    |> Expect.equal [ [ 0, -90, 0, 90 ], [ 180, 90, 180, -90 ] ]
        ]


{-| Which way a footman this many meters along a level's road faces, in
whole degrees anticlockwise from east.
-}
facingAt : Level.Level -> String -> Float -> List Int
facingAt level road meters =
    Game.assaultUnderWay
        { level = level
        , seed = Random.initialSeed 1
        , budget = 0
        , keepHp = 100
        , units =
            Level.lanes level
                |> List.filter (\lane -> Lane.name lane == road)
                |> List.map (\lane -> { kind = Unit.Footman, lane = lane, progress = Length.meters meters, hp = 30 })
        , waiting = []
        , shots = []
        }
        |> Game.units
        |> List.map (Render.Units.facing >> Direction2d.toAngle >> Angle.inDegrees >> round)


{-| A way of seeing: its name and its 3 x 3 matrix on linear RGB.
-}
type alias Vision =
    { name : String
    , matrix : List (List Float)
    }


visions : List Vision
visions =
    [ { name = "normal vision", matrix = [ [ 1, 0, 0 ], [ 0, 1, 0 ], [ 0, 0, 1 ] ] }
    , { name = "protanopia", matrix = [ [ 0.152286, 1.052583, -0.204868 ], [ 0.114503, 0.786281, 0.099216 ], [ -0.003882, -0.048116, 1.051998 ] ] }
    , { name = "deuteranopia", matrix = [ [ 0.367322, 0.860646, -0.227968 ], [ 0.280085, 0.672501, 0.047413 ], [ -0.01182, 0.04294, 0.968881 ] ] }
    , { name = "tritanopia", matrix = [ [ 1.255528, -0.076749, -0.178779 ], [ -0.078411, 0.930809, 0.147602 ], [ 0.004733, 0.691367, 0.3039 ] ] }
    ]


{-| The ground units walk on: the lane and tar, as `Render.Board` draws
them. (Not the spawn tile, which units cross in under a second; see
OPEN-QUESTIONS.)
-}
ground : List ( String, Color )
ground =
    [ ( "lane", Render.Board.laneColor ), ( "tar", Render.Board.tarColor ) ]


colorTest : Vision -> Test
colorTest vision =
    Test.test (vision.name ++ ": every two kinds at least 15 apart, and every kind at least 15 from the lane and tar") <|
        \_ ->
            let
                seen : Color -> ( Float, Float, Float )
                seen =
                    simulate vision >> toLab

                kinds : List ( String, Color )
                kinds =
                    List.map (\kind -> ( (Unit.stats kind).name, Render.Units.colorOf kind )) Unit.all

                tooClose : List ( ( String, Color ), ( String, Color ) ) -> List String
                tooClose =
                    List.filterMap
                        (\( ( nameA, a ), ( nameB, b ) ) ->
                            let
                                d : Float
                                d =
                                    distance (seen a) (seen b)
                            in
                            if d < 15 then
                                Just (nameA ++ " / " ++ nameB ++ " " ++ String.fromInt (round d))

                            else
                                Nothing
                        )
            in
            (tooClose (pairs kinds) ++ tooClose (List.concatMap (\kind -> List.map (Tuple.pair kind) ground) kinds))
                |> Expect.equal []


pairs : List a -> List ( a, a )
pairs list =
    case list of
        first :: rest ->
            List.map (Tuple.pair first) rest ++ pairs rest

        [] ->
            []


toLinear : Float -> Float
toLinear c =
    if c <= 0.04045 then
        c / 12.92

    else
        ((c + 0.055) / 1.055) ^ 2.4


fromLinear : Float -> Float
fromLinear c =
    if c <= 0.0031308 then
        12.92 * c

    else
        1.055 * (c ^ (1 / 2.4)) - 0.055


{-| What someone with this vision sees, as an sRGB color.
-}
simulate : Vision -> Color -> Color
simulate vision color =
    let
        { red, green, blue } =
            Color.toRgba color

        linear : List Float
        linear =
            List.map toLinear [ red, green, blue ]

        row : List Float -> Float
        row weights =
            List.map2 (*) weights linear |> List.sum |> clamp 0 1 |> fromLinear
    in
    case List.map row vision.matrix of
        [ r, g, b ] ->
            Color.rgb r g b

        _ ->
            color


toLab : Color -> ( Float, Float, Float )
toLab color =
    let
        { red, green, blue } =
            Color.toRgba color

        ( r, g, b ) =
            ( toLinear red, toLinear green, toLinear blue )

        f : Float -> Float
        f t =
            if t > 0.008856 then
                t ^ (1 / 3)

            else
                7.787 * t + 16 / 116

        fx : Float
        fx =
            f ((0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.95047)

        fy : Float
        fy =
            f (0.2126 * r + 0.7152 * g + 0.0722 * b)

        fz : Float
        fz =
            f ((0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.08883)
    in
    ( 116 * fy - 16, 500 * (fx - fy), 200 * (fy - fz) )


distance : ( Float, Float, Float ) -> ( Float, Float, Float ) -> Float
distance ( l1, a1, b1 ) ( l2, a2, b2 ) =
    sqrt ((l1 - l2) ^ 2 + (a1 - a2) ^ 2 + (b1 - b2) ^ 2)
