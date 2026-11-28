--!strict
type Constructor<T> = {
    new: () -> T,
    __index: Constructor<T>,
    [string]: any,
}

type Signal = {
    Listeners: {[Connection]: ((...any) -> ())},
    OnceListeners: {[Connection]: ((...any) -> ())},
    OnInvoke: ((...any) -> (...any))?,
    WaitingThreads: {thread},
    Invoke: (self:Signal, ...any) -> ...any,
    Fire: (self:Signal, ...any) -> (),
    Wait: (self:Signal) -> ...any,
    Connect: (self:Signal, listener: ((...any) -> ())) -> Connection,
    Once: (self:Signal, listener: ((...any) -> ())) -> Connection,
    Destroy: (self:Signal) -> ()
}

type Connection = {
    Disconnect: (self:Connection) -> (),
    Signal: Signal,
    Connected: boolean
}

local Connection:any = {} :: Constructor<Connection>
Connection.__index = Connection

function Connection.new(signal:Signal) : Connection
    local newConnection : any = setmetatable({
        Signal = signal,
        Connected = true
    }, Connection)
    return newConnection :: Connection
end

function Connection.Disconnect(self:Connection) : ()
    if self.Connected == false then
        return
    end
    if self.Signal.Listeners[self] then
        self.Signal.Listeners[self] = nil
    elseif self.Signal.OnceListeners[self] then
        self.Signal.OnceListeners[self] = nil
    end
    self.Connected = false
    return
end

local Signal:any = {} :: Constructor<Signal>
Signal.__index = Signal

function Signal.new() : Signal
    local newSignal : any = setmetatable({
        Listeners = {},
        OnceListeners = {},
        WaitingThreads = {}
    }, Signal)
    return newSignal :: Signal
end

function Signal.Invoke(self:Signal, ...:any) : ...any
    if not self.OnInvoke then
        return
    end
    return self.OnInvoke(...)
end

function Signal.Fire(self:Signal, ...:any) : ()
    for _, listener in pairs(self.Listeners) do
        task.spawn(listener, ...)
    end
    for connection, listener in pairs(self.OnceListeners) do
        task.spawn(listener, ...)
        connection.Connected = false
    end
    for _, thread in ipairs(self.WaitingThreads) do
        task.spawn(thread, ...)
    end
    table.clear(self.WaitingThreads)
    table.clear(self.OnceListeners)
    return
end

function Signal.Wait(self:Signal) : (...any)
    self.WaitingThreads[#self.WaitingThreads + 1] = coroutine.running()
    return coroutine.yield()
end

function Signal.Connect(self:Signal, listener: ((...any) -> ())) : Connection
    local connection:Connection = Connection.new(self)
    self.Listeners[connection] = listener
    return connection
end

function Signal.Once(self:Signal, listener: ((...any) -> ())) : Connection
    local connection:Connection = Connection.new(self)
    self.OnceListeners[connection] = listener
    return connection
end

function Signal.Destroy(self:Signal) : ()    
    table.clear(self.Listeners)
    table.clear(self.OnceListeners)
    for _, thread in ipairs(self.WaitingThreads) do
        task.cancel(thread)
    end
    table.clear(self.WaitingThreads)
    setmetatable(self, nil)
    return
end

return Signal
