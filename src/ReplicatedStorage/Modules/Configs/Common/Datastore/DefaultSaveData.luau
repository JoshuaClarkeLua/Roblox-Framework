export type SessionInfo = {
	Id: string,
	JoinTime: number,
	LeaveTime: number,
}

local Data = {
	Settings = {},
	ProductPurchases = {} :: { [number]: number },
	FirstJoinTime = -1,
	SessionCount = 0,
	SavedSession = nil :: SessionInfo?,
	TotalPlaytime = 0,
}

export type Data = typeof(Data)
return Data