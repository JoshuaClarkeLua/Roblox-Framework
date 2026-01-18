return function(player: Player, sound: Sound): ()
	script.Parent.PlaySound:FireClient(player, sound)
end
