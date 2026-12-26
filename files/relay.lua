-- One local worker per transport. Only Mihomo is an upstream.
local socket = require "socket"
local tcp = arg[1] == "tcp"
local host = "127.0.0.1"
local listener = assert(tcp and socket.tcp() or socket.udp())
assert(listener:setsockname(host,5453))
if tcp then assert(listener:listen(32)) end

local function resolve(q)
  if not q or #q < 12 then return end
  local u = socket.udp()
  if not u then return end
  u:settimeout(4)
  local reply
  if u:setpeername(host,1053) and u:send(q) then
    reply = u:receive(65535)
  end
  u:close()
  if reply and #reply >= 12 and reply:sub(1,2)==q:sub(1,2) then return reply end
end

while true do
  if tcp then
    local c = listener:accept()
    if c then
      c:settimeout(4)
      local h = c:receive(2)
      if h then
        local answer = resolve(c:receive(h:byte(1)*256+h:byte(2)))
        if answer then
          c:send(string.char(math.floor(#answer/256),#answer%256)..answer)
        end
      end
      c:close()
    end
  else
    local q,ip,port = listener:receivefrom(65535)
    local answer = resolve(q)
    if answer then listener:sendto(answer,ip,port) end
  end
end
