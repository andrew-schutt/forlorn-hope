module Game.Lane exposing (Definition, Heading(..), Lane, definition, fromDefinition, gateStop, length, name, pointAt, sapStop, tileAt, tiles)

{-| Lanes: the roads units walk from the edge of the board to the keep. A
level writes each lane as a `Definition`; units and orders carry the `Lane`
made from it. `Game.Level` checks that a level's lanes make sense together
and on its board.
-}

import Game.Board as Board exposing (Tile)
import Game.World exposing (WorldCoordinates)
import Length exposing (Length, Meters)
import LineSegment2d exposing (LineSegment2d)
import Point2d exposing (Point2d)
import Polyline2d exposing (Polyline2d)
import Quantity


{-| A lane as a level writes it: a path from its spawn tile, `start`, to
the keep, as straight legs, each a compass heading and a number of tiles,
so a lane cannot contain a diagonal step.
-}
type alias Definition =
    { name : String
    , start : Tile
    , legs : List ( Heading, Int )
    }


{-| A lane, with its tiles, path and length worked out once (by
`fromDefinition`), not every time a unit walks or a tower measures. Only
this module can make one, so its tiles and path always match its
definition.
-}
type Lane
    = Lane
        { definition : Definition
        , tiles : List Tile
        , legs : List Leg
        , end : Point2d Meters WorldCoordinates
        , length : Length
        }


{-| One straight stretch between two bends. Its length is kept because `pointAt`
needs it for every unit, many times a tick, and working it out takes a square
root.
-}
type alias Leg =
    { line : LineSegment2d Meters WorldCoordinates
    , length : Length
    }


type Heading
    = North
    | East
    | South
    | West


{-| Build a lane from its definition. This checks nothing: whether the lane
fits a board and reaches a keep is for `Game.Level.fromDefinition` to say.
-}
fromDefinition : Definition -> Lane
fromDefinition given =
    let
        path : Polyline2d Meters WorldCoordinates
        path =
            pathOf given
    in
    Lane
        { definition = given
        , tiles = tilesOf given
        , legs = List.map (\line -> { line = line, length = LineSegment2d.length line }) (Polyline2d.segments path)
        , end = List.reverse (Polyline2d.vertices path) |> List.head |> Maybe.withDefault Point2d.origin
        , length = Polyline2d.length path
        }


{-| The lane as the level wrote it.
-}
definition : Lane -> Definition
definition (Lane lane) =
    lane.definition


{-| The lane's name, unique within its level.
-}
name : Lane -> String
name (Lane lane) =
    lane.definition.name


{-| Every tile a lane covers, in walking order from spawn to keep.
-}
tiles : Lane -> List Tile
tiles (Lane lane) =
    lane.tiles


tilesOf : Definition -> List Tile
tilesOf lane =
    List.foldl
        (\( heading, count ) ( current, walked ) ->
            ( move heading (max 0 count) current
            , walked ++ List.map (\steps -> move heading steps current) (List.range 1 count)
            )
        )
        ( lane.start, [ lane.start ] )
        lane.legs
        |> Tuple.second


move : Heading -> Int -> Tile -> Tile
move heading distance tile =
    case heading of
        North ->
            { tile | row = tile.row + distance }

        East ->
            { tile | column = tile.column + distance }

        South ->
            { tile | row = tile.row - distance }

        West ->
            { tile | column = tile.column - distance }


{-| The lane tile a unit stands on at this distance along its lane: tile
k's center is k meters along, so it is the tile from half a meter before
its center up to just short of half a meter after. Distances before the
start or past the end give the first or last tile.
-}
tileAt : Lane -> Length -> Maybe Tile
tileAt (Lane lane) distance =
    let
        index : Int
        index =
            clamp 0 (List.length lane.tiles - 1) (floor (Length.inMeters distance + 0.5))
    in
    List.head (List.drop index lane.tiles)


{-| The path units walk along a lane: from tile center to tile center, through
the start tile and the tile at the end of every leg.
-}
pathOf : Definition -> Polyline2d Meters WorldCoordinates
pathOf lane =
    List.foldl
        (\( heading, count ) ( current, corners ) ->
            let
                corner : Tile
                corner =
                    move heading count current
            in
            ( corner, corner :: corners )
        )
        ( lane.start, [ lane.start ] )
        lane.legs
        |> Tuple.second
        |> List.reverse
        |> List.map Board.tileCenter
        |> Polyline2d.fromVertices


{-| Where a unit on this lane stops in front of a gate at this tile: half a
tile before the tile's center, at its near edge. `Nothing` if the tile
isn't on the lane. (A lane's tiles are one meter apart along its path, so
the k-th tile's center is k meters from the start.)
-}
gateStop : Lane -> Tile -> Maybe Length
gateStop (Lane lane) tile =
    indexOfFirst (\candidate -> candidate == tile) 0 lane.tiles
        |> Maybe.map (\index -> Length.meters (toFloat index - 0.5))


{-| The place of the first tile that passes the test, if one does, counting on
from this number. Every unit asks for its next stop in every tick, so this
looks no further than it must.
-}
indexOfFirst : (Tile -> Bool) -> Int -> List Tile -> Maybe Int
indexOfFirst passes index candidates =
    case candidates of
        tile :: rest ->
            if passes tile then
                Just index

            else
                indexOfFirst passes (index + 1) rest

        [] ->
            Nothing


{-| Where a sapper on this lane stops to attack a tower at this tile: at
the center of the first lane tile (in walking order) that shares an edge
with the tower. Towers that only touch the lane at a corner don't count,
and neither do the spawn tile (a sapper stopped there would block the
lane, since the next unit can't enter until the last has walked
`Battle.spawnSpacing`) or the last tile (a sapper there has reached the
keep). `Nothing` if no other lane tile touches the tower.
-}
sapStop : Lane -> Tile -> Maybe Length
sapStop (Lane lane) tower =
    case indexOfFirst (\tile -> Board.isNeighbor tile tower) 1 (List.drop 1 lane.tiles) of
        Just index ->
            let
                lastIndex : Int
                lastIndex =
                    List.length lane.tiles - 1
            in
            if index < lastIndex then
                Just (Length.meters (toFloat index))

            else
                Nothing

        Nothing ->
            Nothing


length : Lane -> Length
length (Lane lane) =
    lane.length


{-| The point a given distance along a lane's path. Distances before the
start or past the end are clamped to the path's ends.
-}
pointAt : Lane -> Length -> Point2d Meters WorldCoordinates
pointAt (Lane lane) distance =
    alongLegs lane.end lane.legs (Quantity.max Quantity.zero distance)


{-| The point this far along these legs, or `end` if there are none.
-}
alongLegs : Point2d Meters WorldCoordinates -> List Leg -> Length -> Point2d Meters WorldCoordinates
alongLegs end legs remaining =
    case legs of
        [] ->
            end

        [ last ] ->
            LineSegment2d.interpolate last.line (fractionOf last remaining)

        leg :: rest ->
            if remaining |> Quantity.lessThanOrEqualTo leg.length then
                LineSegment2d.interpolate leg.line (fractionOf leg remaining)

            else
                alongLegs end rest (remaining |> Quantity.minus leg.length)


fractionOf : Leg -> Length -> Float
fractionOf leg distance =
    if leg.length |> Quantity.greaterThanZero then
        clamp 0 1 (Quantity.ratio distance leg.length)

    else
        0
