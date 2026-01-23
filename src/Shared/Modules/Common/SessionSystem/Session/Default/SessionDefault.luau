local SaveDefault = require(script.Parent.SaveDefault)

local SessionData = {
	LastSession = nil :: SaveDefault.SessionInfo?,
}
export type Data = typeof(SessionData)
return SessionData