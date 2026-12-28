module Session exposing (Msg(..), Session, advance, forgetHover, game, left, outcome, start, telemetry, update)

{-| A level being played, from choosing it to leaving it: what the player
sees and holds (`Session`), what they can do (`Msg`), and what each of those
does (`update`). The rules are the game's; this decides when to call them.

`Hud` and `BoardView` draw it. `Main` starts one when a level is chosen and
drops it on leaving, so nothing stale can carry over.

-}

import Aim exposing (Aim(..))
import Browser.Events exposing (Visibility(..))
import Game exposing (Game, Outcome(..), Status(..))
import Game.Armory exposing (Upgrades)
import Game.Battle as Battle
import Game.Board exposing (Tile)
import Game.Clock as Clock exposing (Clock)
import Game.Command as Command exposing (Command)
import Game.Lane as Lane exposing (Lane)
import Game.Level as Level exposing (Level)
import Game.Tower as Tower
import Game.Unit as Unit exposing (UnitKind)
import LevelInPlay exposing (LevelInPlay)
import Random
import Telemetry exposing (Event, Prop(..))
import UnitChoice exposing (UnitChoice)


{-| A level being played: the game and its board, the clock that ticks it,
the unit the deploy buttons send, the tile under the mouse, and whether
the next board click aims a command.
-}
type alias Session =
    { play : LevelInPlay
    , clock : Clock
    , unitChoice : UnitChoice
    , hoveredTile : Maybe Tile
    , aim : Aim
    }


{-| What the player can do on a level without leaving it, and the browser
tab being hidden or shown.
-}
type Msg
    = SelectUnitType UnitKind
    | DeployToLane Lane
    | StartAssault
    | PauseGame
    | ResumeGame
    | ChangeSpeed Clock.Speed
    | RestartGame
    | PointAtTile (Maybe Tile)
    | AimCommand Command
    | UseCommandAt Command Tile
    | TakeBackOrder Int Battle.Order
    | HoldEntry Lane
    | OpenEntry Lane
    | ChargeEntry Lane
    | MarkTower Tile
    | TabVisibilityChanged Visibility


{-| A fresh session on a level: a new game from `seed` with an army that has
these upgrades, a running clock,
nothing hovered, and the level's first unit selected.
-}
start : Upgrades -> Level -> Random.Seed -> Session
start upgrades level seed =
    { play = LevelInPlay.start upgrades level seed
    , clock = Clock.start
    , unitChoice = UnitChoice.forLevel level
    , aim = NotAiming
    , hoveredTile = Nothing
    }


{-| The game being played.
-}
game : Session -> Game
game session =
    LevelInPlay.game session.play


changeGame : (Game -> Game) -> Session -> Session
changeGame change session =
    { session | play = LevelInPlay.mapGame change session.play }



-- UPDATE


{-| One thing the player did. An aim the game no longer allows is dropped
afterwards (`dropLapsedAim`).
-}
update : Msg -> Session -> Session
update msg session =
    dropLapsedAim (respond msg session)


respond : Msg -> Session -> Session
respond msg session =
    case msg of
        SelectUnitType kind ->
            { session | unitChoice = UnitChoice.select kind session.unitChoice }

        DeployToLane lane ->
            changeGame (Game.deploy (UnitChoice.selected session.unitChoice) lane) session

        AimCommand command ->
            -- The button toggles: picking the command being aimed puts it
            -- down. A command that can't be used now isn't picked up.
            if Aim.inForce (game session) session.aim == Aiming command then
                { session | aim = NotAiming }

            else if Game.canCommand command (game session) then
                { session | aim = Aiming command }

            else
                session

        UseCommandAt command tile ->
            changeGame (Game.command command tile) { session | aim = NotAiming }

        TakeBackOrder place order ->
            changeGame (Game.takeBack place order) session

        HoldEntry lane ->
            changeGame (Game.hold lane) session

        OpenEntry lane ->
            changeGame (Game.open lane) session

        ChargeEntry lane ->
            changeGame (Game.charge lane) session

        MarkTower tile ->
            -- A click marks what it points at, and on a touch screen, which
            -- has no hover, a tap must describe the tower too.
            changeGame (Game.markTower tile) { session | hoveredTile = Just tile }

        StartAssault ->
            changeGame Game.startAssault session

        PauseGame ->
            -- Only the assault has anything moving to pause.
            if Game.isInAssault (game session) then
                { session | clock = Clock.pause Clock.PlayerPaused session.clock }

            else
                session

        ResumeGame ->
            { session | clock = Clock.resume session.clock }

        ChangeSpeed speed ->
            -- The speed control is shown only during the assault.
            if Game.isInAssault (game session) then
                { session | clock = Clock.setSpeed speed session.clock }

            else
                session

        RestartGame ->
            -- A pause belongs to the assault it interrupted, not to the new
            -- game; the chosen speed is the player's, so it stays. The
            -- selected unit goes back to the level's first, as on a fresh
            -- level (the owner's choice: a player once restarted and sent
            -- 15 scouts thinking footmen were selected).
            changeGame Game.restart
                { session
                    | clock = Clock.restart session.clock
                    , unitChoice = UnitChoice.forLevel (Game.level (game session))
                    , aim = NotAiming
                }

        PointAtTile tile ->
            { session | hoveredTile = tile }

        TabVisibilityChanged Hidden ->
            case Game.status (game session) of
                Assault _ ->
                    { session | clock = Clock.pause Clock.TabHidden session.clock }

                -- Nothing is moving while planning, between waves or after
                -- the end, so there is nothing to protect by pausing.
                Planning ->
                    session

                BetweenWaves ->
                    session

                Over _ ->
                    session

        TabVisibilityChanged Visible ->
            session


{-| An animation frame: the clock says how many ticks the game runs.
-}
advance : Float -> Session -> Session
advance deltaMs session =
    let
        ( ticks, clock ) =
            Clock.advance deltaMs session.clock
    in
    dropLapsedAim (changeGame (Game.steps ticks) { session | clock = clock })


{-| The board moved under the mouse (the window was resized), so the
hovered tile is stale; the next mouse move picks again.
-}
forgetHover : Session -> Session
forgetHover session =
    { session | hoveredTile = Nothing }


{-| An aim the game no longer allows (out of money, no units on the field,
the wave over) is put down for good, so it can't come back by itself when
the command is allowed again (a refund, the next wave).
-}
dropLapsedAim : Session -> Session
dropLapsedAim session =
    { session | aim = Aim.inForce (game session) session.aim }



-- TELEMETRY


{-| What the player just did on a level, as events, from the message and the
session before and after it. `Main.telemetry` says what is sent and why.
-}
telemetry : Msg -> Session -> Session -> List Event
telemetry msg session after =
    let
        before : Game
        before =
            game session

        now : Game
        now =
            game after

        paidFor : ( String, Prop )
        paidFor =
            ( "accepted", Flag (Game.budget now < Game.budget before) )

        playerPaused : Session -> Bool
        playerPaused s =
            Clock.pausedBecause s.clock == Just Clock.PlayerPaused

        onLevel : String -> List ( String, Prop ) -> List Event
        onLevel name props =
            [ Event name (levelProp before :: props) ]

        atEntry : String -> Lane -> List ( String, Prop ) -> List Event
        atEntry name lane props =
            onLevel name (( "lane", Text (Lane.name lane) ) :: props)
    in
    case msg of
        RestartGame ->
            onLevel "level.restarted" [ ( "stage", Text (stageName before) ), waveProp before ]

        SelectUnitType kind ->
            onLevel "unit.selected" [ ( "unit", Text (Unit.stats kind).name ) ]

        DeployToLane lane ->
            onLevel "unit.ordered" [ ( "unit", Text (Unit.stats (UnitChoice.selected session.unitChoice)).name ), ( "lane", Text (Lane.name lane) ), paidFor ]

        TakeBackOrder _ order ->
            if Game.budget now > Game.budget before then
                onLevel "order.taken_back" [ ( "unit", Text (Unit.stats order.kind).name ), ( "lane", Text (Lane.name order.lane) ) ]

            else
                []

        HoldEntry lane ->
            if Game.isHolding lane now && not (Game.isHolding lane before) then
                atEntry "entry.held" lane []

            else
                []

        OpenEntry lane ->
            if Game.isHolding lane before && not (Game.isHolding lane now) then
                atEntry "entry.opened" lane []

            else
                []

        ChargeEntry lane ->
            if Game.canCharge lane before then
                atEntry "entry.charged" lane [ ( "units", Whole (List.length (Game.mustered lane before)) ) ]

            else
                []

        MarkTower _ ->
            case ( Game.markedTower before, Game.markedTower now ) of
                ( _, Just tower ) ->
                    if Game.markedTower before == Just tower then
                        []

                    else
                        onLevel "tower.marked" [ ( "tower", Text (Tower.stats tower.kind).name ) ]

                ( Just tower, Nothing ) ->
                    onLevel "tower.unmarked" [ ( "tower", Text (Tower.stats tower.kind).name ) ]

                ( Nothing, Nothing ) ->
                    []

        StartAssault ->
            if Game.isInAssault now && not (Game.isInAssault before) then
                onLevel "assault.started" [ waveProp before ]

            else
                []

        PauseGame ->
            if playerPaused after && not (playerPaused session) then
                onLevel "game.paused" [ waveProp before ]

            else
                []

        ResumeGame ->
            if playerPaused session && not (playerPaused after) then
                onLevel "game.resumed" [ waveProp before ]

            else
                []

        ChangeSpeed speed ->
            if Clock.speed after.clock /= Clock.speed session.clock then
                onLevel "game.speed_changed" [ ( "speed", Text (speedName speed) ) ]

            else
                []

        AimCommand command ->
            if after.aim == Aiming command && session.aim /= Aiming command then
                onLevel "command.aimed" [ ( "command", Text (Command.stats command).name ) ]

            else
                []

        UseCommandAt command tile ->
            onLevel "command.used" [ ( "command", Text (Command.stats command).name ), ( "column", Whole tile.column ), ( "row", Whole tile.row ), paidFor ]

        PointAtTile _ ->
            []

        TabVisibilityChanged _ ->
            []


{-| `level.left`: how far the player had got.
-}
left : Session -> Event
left session =
    Event "level.left" [ levelProp (game session), ( "stage", Text (stageName (game session)) ), waveProp (game session) ]


{-| `level.won` or `level.lost` when this message ended the game being
played: it was not over before, and is after. A new game (a restart, or
the next level) is never an ending. A win says how well it went, to show
whether the goals are set well.
-}
outcome : Session -> Session -> List Event
outcome session after =
    let
        ended : String -> List ( String, Prop ) -> List Event
        ended name more =
            [ Event name ([ levelProp (game after), waveProp (game after) ] ++ more) ]
    in
    case ( isOver (game session), Game.status (game after) ) of
        ( False, Over Victory ) ->
            ended "level.won" [ ( "budget_left", Whole (Game.savings (game after)) ), ( "survivors", Whole (Game.survivors (game after)) ) ]

        ( False, Over Defeat ) ->
            ended "level.lost" []

        _ ->
            []


levelProp : Game -> ( String, Prop )
levelProp given =
    ( "level", Text (Level.name (Game.level given)) )


waveProp : Game -> ( String, Prop )
waveProp given =
    ( "wave", Whole (Game.wave given) )


isOver : Game -> Bool
isOver given =
    case Game.status given of
        Over _ ->
            True

        Planning ->
            False

        BetweenWaves ->
            False

        Assault _ ->
            False


{-| How far the player had got, for leaving or restarting a level.
-}
stageName : Game -> String
stageName given =
    case Game.status given of
        Planning ->
            "planning"

        BetweenWaves ->
            "between_waves"

        Assault _ ->
            "assault"

        Over Victory ->
            "won"

        Over Defeat ->
            "lost"


speedName : Clock.Speed -> String
speedName speed =
    case speed of
        Clock.Normal ->
            "normal"

        Clock.Double ->
            "double"
