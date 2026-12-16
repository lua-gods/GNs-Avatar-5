local api = {}

-- I stole this from NikoSolstice
local smallcaps = "a:ᴀ,b:ʙ,c:ᴄ,d:ᴅ,e:ᴇ,f:ꜰ,g:ɢ,h:ʜ,i:ɪ,j:ᴊ,k:ᴋ,l:ʟ,m:ᴍ,n:ɴ,o:ᴏ,p:ᴘ,q:ǫ,r:ʀ,s:ꜱ,t:ᴛ,u:ᴜ,v:ᴠ,w:ᴡ,x:x,y:ʏ,z:ᴢ"

---@param text string
---@return string
function api.toSmallCaps(text)
	return (text:gsub("[%a]", function(ch)
		return smallcaps:match(ch .. ":([^,]+)")
	end))
end

return api