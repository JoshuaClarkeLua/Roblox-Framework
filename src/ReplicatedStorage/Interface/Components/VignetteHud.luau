local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Fusion = require(ReplicatedStorage.Packages.Fusion)
local FusionUtil = require(ReplicatedStorage.Utils.FusionUtil)

local SCREEN = ReplicatedStorage.Assets.Interface.Effects

return function(scope: FusionUtil.ScopeFusion)
    local player = Players.LocalPlayer
    local gui = player.PlayerGui
    return function(props: {
        Visible: Fusion.UsedAs<boolean>,
        lowHealthTransparency: Fusion.UsedAs<number>,
    })
        local screen = SCREEN:Clone()
        local lowHealthVignette = screen.low_health

        scope:Hydrate(screen)({
            Parent = gui,
            Enabled = props.Visible,
        })

        scope:Hydrate(lowHealthVignette)({
            Visible = props.Visible,
            ImageTransparency = scope:Computed(function(use, scope)
                return use(props.lowHealthTransparency)
            end),
        })

        return screen
    end
end