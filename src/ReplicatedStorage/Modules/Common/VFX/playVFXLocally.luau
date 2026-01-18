return function(player: Player, vfx: Instance, target: CFrame | BasePart | Attachment, offset: CFrame?): ()
	script.Parent.PlayVFX:FireClient(player, vfx, target, offset)
end
