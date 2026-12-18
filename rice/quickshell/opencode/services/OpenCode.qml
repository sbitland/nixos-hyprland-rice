pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

/**
 * Thin GUI-side client for the local OpenCode service.
 *
 * It discovers the shared service from ~/.local/state/opencode/service.json
 * (or OPENCODE_URL / OPENCODE_PASSWORD), then talks to the same HTTP API the
 * TUI uses: sessions, models, agents, prompts, tools and the SSE event stream.
 * No separate backend is involved, so a chat opened here is a real OpenCode
 * session with the same tools, permissions and history as `opencode`.
 */
Item {
    id: api

    property string baseUrl: ""
    property string password: ""
    property bool envOverride: false
    property string stateDir: Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") || "/tmp") + "/.local/state"
    property string homeDir: Quickshell.env("HOME") || ""

    property string status: "connecting" // connecting | online | offline
    property string statusMessage: "Connecting to OpenCode…"
    property string noticeText: ""
    property int noticeSeq: 0

    property var sessions: []
    property var messages: []
    property var models: []
    property var agents: []
    property var commands: []
    property var messageStore: ({})
    property var pendingPermissions: []
    property var usage: ({})

    property string currentSessionId: ""
    property var currentSession: null
    property var model: null        // Model.Ref: { id, providerID }
    property string agent: ""
    property bool busy: false

    signal sessionsUpdated()
    signal messagesUpdated()
    signal apiStateChanged()
    signal catalogUpdated()
    signal notice(string text)

    // ------------------------------------------------------------------
    // Discovery / authentication
    // ------------------------------------------------------------------

    FileView {
        id: serviceFile
        path: api.stateDir + "/opencode/service.json"
        watchChanges: true

        onLoaded: api.applyServiceFile(serviceFile.text())
        onLoadFailed: {
            if (!api.envOverride) {
                api.status = "offline";
                api.statusMessage = "OpenCode service not running — start it with `opencode`";
                api.apiStateChanged();
            }
        }
    }

    Timer {
        id: reconnectTimer
        interval: 3000
        repeat: false
        running: false
        onTriggered: api.check()
    }

    Timer {
        id: refreshTimer
        interval: 20000
        repeat: true
        running: api.status === "online"
        onTriggered: {
            if (api.status !== "online") {
                api.retry();
                return;
            }
            api.refreshSessions();
            api.connectEvents();
        }
    }

    Timer {
        id: noticeTimer
        interval: 6000
        repeat: false
        onTriggered: {
            api.noticeText = "";
            api.apiStateChanged();
        }
    }

    Timer {
        id: streamTimer
        interval: 1200
        repeat: true
        running: api.busy && api.status === "online"
        onTriggered: {
            if (api.currentSessionId)
                api.loadMessages(api.currentSessionId);
        }
    }

    Component.onCompleted: {
        const envUrl = Quickshell.env("OPENCODE_URL") || Quickshell.env("OPENCODE_BASE_URL") || "";
        if (envUrl) {
            api.envOverride = true;
            api.baseUrl = envUrl.replace(/\/+$/, "");
            api.password = Quickshell.env("OPENCODE_PASSWORD") || "";
            api.check();
        } else {
            serviceFile.reload();
        }
    }

    function applyServiceFile(text) {
        if (api.envOverride)
            return;
        let info;
        try {
            info = JSON.parse(text);
        } catch (e) {
            return;
        }
        if (!info || !info.url)
            return;
        const url = String(info.url).replace(/\/+$/, "");
        const pass = info.password || "";
        if (url !== api.baseUrl || pass !== api.password) {
            // The service restarts with a new port/password. Drop the old
            // event stream so it reconnects against the new endpoint.
            api.disconnectEvents();
            api.baseUrl = url;
            api.password = pass;
        }
        api.check();
    }

    function setStatus(next, message) {
        api.status = next;
        api.statusMessage = message || "";
        api.apiStateChanged();
    }

    function showNotice(text) {
        api.noticeText = text;
        api.noticeSeq++;
        api.notice(""); // signal payload is in noticeText
        noticeTimer.restart();
    }

    function b64(str) {
        const table = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
        let out = "";
        let i = 0;
        while (i < str.length) {
            const c1 = str.charCodeAt(i++) & 0xff;
            const c2 = i < str.length ? (str.charCodeAt(i++) & 0xff) : -1;
            const c3 = i < str.length ? (str.charCodeAt(i++) & 0xff) : -1;
            const e1 = c1 >> 2;
            const e2 = ((c1 & 3) << 4) | (c2 >= 0 ? (c2 >> 4) : 0);
            const e3 = c2 >= 0 ? (((c2 & 15) << 2) | (c3 >= 0 ? (c3 >> 6) : 0)) : 64;
            const e4 = c3 >= 0 ? (c3 & 63) : 64;
            out += table.charAt(e1) + table.charAt(e2)
                + (e3 === 64 ? "=" : table.charAt(e3))
                + (e4 === 64 ? "=" : table.charAt(e4));
        }
        return out;
    }

    function authHeader() {
        return "Basic " + api.b64("opencode:" + api.password);
    }

    function modelRef(model) {
        const ref = { id: model.modelID || model.id, providerID: model.providerID };
        if (model.variant)
            ref.variant = model.variant;
        return ref;
    }

    function request(method, path, body, callback) {
        if (!api.baseUrl) {
            if (callback)
                callback(false, { message: "OpenCode service address is unknown" });
            return;
        }
        const xhr = new XMLHttpRequest();
        xhr.open(method, api.baseUrl + path, true);
        if (api.password)
            xhr.setRequestHeader("Authorization", api.authHeader());
        if (body !== undefined && body !== null)
            xhr.setRequestHeader("Content-Type", "application/json");
        xhr.onreadystatechange = () => {
            if (xhr.readyState !== 4)
                return;
            let data = null;
            try {
                data = xhr.responseText ? JSON.parse(xhr.responseText) : null;
            } catch (e) {
                data = null;
            }
            const ok = xhr.status >= 200 && xhr.status < 300;
            if (ok && api.status !== "online")
                api.setStatus("online", "Connected to " + api.baseUrl);
            if (callback)
                callback(ok, data);
        };
        try {
            xhr.send(body === undefined || body === null ? null : JSON.stringify(body));
        } catch (e) {
            api.setStatus("offline", String(e));
            if (callback)
                callback(false, { message: String(e) });
        }
    }

    function retry() {
        if (api.envOverride)
            api.check();
        else
            serviceFile.reload();
    }

    function check() {
        if (!api.baseUrl) {
            api.setStatus("offline", "Waiting for the OpenCode service…");
            return;
        }
        api.request("GET", "/api/info", null, (ok, data) => {
            if (ok) {
                api.setStatus("online", "Connected to " + api.baseUrl);
                api.refreshAll();
                api.connectEvents();
            } else {
                api.setStatus("offline", (data && (data.message || data.error)) || "OpenCode service unreachable");
                reconnectTimer.restart();
            }
        });
    }

    // ------------------------------------------------------------------
    // Catalogues: sessions, models, agents, commands
    // ------------------------------------------------------------------

    function refreshAll() {
        api.refreshSessions();
        api.refreshModels();
        api.refreshAgents();
        api.refreshCommands();
    }

    function refreshSessions(callback) {
        api.request("GET", "/api/session?limit=50", null, (ok, data) => {
            if (!ok || !data || !Array.isArray(data.data))
                return;
            const list = data.data.slice().sort((a, b) => (b.time?.updated || 0) - (a.time?.updated || 0));
            api.sessions = list;
            api.sessionsUpdated();

            const stillThere = list.some(s => s.id === api.currentSessionId);
            if (!stillThere) {
                if (list.length > 0)
                    api.openSession(list[0].id);
                else
                    api.clearSession();
            } else {
                const current = list.find(s => s.id === api.currentSessionId);
                if (current)
                    api.currentSession = current;
            }
            if (callback)
                callback();
        });
    }

    function refreshModels() {
        api.request("GET", "/api/model", null, (ok, data) => {
            if (!ok || !data || !Array.isArray(data.data))
                return;
            const list = data.data.filter(m => m.enabled !== false && (m.type === "chat" || !m.type));
            api.models = list;
            api.catalogUpdated();
        });
        api.request("GET", "/api/model/default", null, (ok, data) => {
            if (ok && data && data.data && !api.model)
                api.model = {
                    id: data.data.modelID || data.data.id,
                    providerID: data.data.providerID,
                    variant: data.data.variant,
                    name: data.data.name
                };
        });
    }

    function refreshAgents() {
        api.request("GET", "/api/agent", null, (ok, data) => {
            if (!ok || !data || !Array.isArray(data.data))
                return;
            api.agents = data.data.filter(a => !a.hidden && (a.mode === "primary" || a.mode === "all"));
            api.catalogUpdated();
        });
    }

    function refreshCommands() {
        api.request("GET", "/api/command", null, (ok, data) => {
            if (ok && data && Array.isArray(data.data))
                api.commands = data.data;
        });
    }

    function clearSession() {
        api.currentSessionId = "";
        api.currentSession = null;
        api.messages = [];
        api.busy = false;
        api.messagesUpdated();
        api.apiStateChanged();
    }

    function openSession(id) {
        if (!id || id === api.currentSessionId)
            return;
        api.currentSessionId = id;
        api.messages = (api.messageStore[id] || []).slice();
        api.busy = false;
        api.pendingPermissions = [];
        api.messagesUpdated();
        api.apiStateChanged();
        api.request("GET", "/api/session/" + encodeURIComponent(id), null, (ok, data) => {
            if (!ok || !data || !data.data)
                return;
            api.currentSession = data.data;
            if (data.data.model)
                api.model = Object.assign({}, data.data.model);
            if (data.data.agent)
                api.agent = data.data.agent;
            api.apiStateChanged();
        });
        api.loadMessages(id);
        api.request("GET", "/api/session/" + encodeURIComponent(id) + "/permission", null, (ok, data) => {
            if (ok && data && Array.isArray(data.data))
                api.pendingPermissions = data.data.filter(p => p.sessionID === id);
        });
    }

    function newSession() {
        const body = { title: "New chat" };
        if (api.model)
            body.model = api.modelRef(api.model);
        if (api.agent)
            body.agent = api.agent;
        api.request("POST", "/api/session", body, (ok, data) => {
            if (ok && data && data.data) {
                api.clearSession();
                api.refreshSessions(() => api.openSession(data.data.id));
            } else {
                api.showNotice("Could not create a session");
            }
        });
    }

    function renameSession(id, title) {
        if (!id || !title)
            return;
        api.request("PATCH", "/api/session/" + encodeURIComponent(id), { title: title }, (ok) => {
            if (ok)
                api.refreshSessions();
            else
                api.showNotice("Could not rename the session");
        });
    }

    function deleteSession(id) {
        if (!id)
            return;
        api.request("DELETE", "/api/session/" + encodeURIComponent(id), null, (ok) => {
            if (!ok) {
                api.showNotice("Could not delete the session");
                return;
            }
            delete api.messageStore[id];
            api.messageStore = api.messageStore;
            api.clearSession();
            api.refreshSessions();
        });
    }

    // ------------------------------------------------------------------
    // Messages
    // ------------------------------------------------------------------

    function parseMessages(raw) {
        const out = [];
        for (const m of (raw || [])) {
            if (m.type === "user") {
                out.push({
                    id: m.id,
                    role: "user",
                    text: m.text || "",
                    reasoning: "",
                    reasoningBlocks: {},
                    tools: [],
                    blocks: {},
                    pending: false,
                    time: m.time?.created || 0
                });
            } else if (m.type === "assistant") {
                let text = "";
                const reasoningBlocks = {};
                const tools = [];
                const blocks = {};
                for (const c of (m.content || [])) {
                    if (c.type === "text") {
                        text += c.text;
                        blocks[Object.keys(blocks).length] = c.text;
                    } else if (c.type === "reasoning") {
                        reasoningBlocks[Object.keys(reasoningBlocks).length] = c.text;
                    } else if (c.type === "tool") {
                        tools.push({
                            id: c.id,
                            name: c.name || "tool",
                            status: c.state?.status || "completed",
                            input: c.state?.input ? JSON.stringify(c.state.input) : "",
                            error: c.state?.error?.message || ""
                        });
                    }
                }
                out.push({
                    id: m.id,
                    role: "assistant",
                    text: text,
                    reasoning: api.joinBlocks(reasoningBlocks),
                    reasoningBlocks: reasoningBlocks,
                    tools: tools,
                    blocks: blocks,
                    pending: false,
                    time: m.time?.created || 0,
                    error: m.error?.message || ""
                });
            }
        }
        return out;
    }

    function loadMessages(id) {
        if (!id)
            return;
        api.request("GET", "/api/session/" + encodeURIComponent(id) + "/message?limit=100&order=asc", null, (ok, data) => {
            if (!ok || !data || !Array.isArray(data.data))
                return;
            const parsed = api.parseMessages(data.data);
            if (id === api.currentSessionId) {
                // Keep a live placeholder if a response is still streaming,
                // otherwise the polled copy would replace it and flicker.
                const live = (api.messageStore[id] || []).find(m => m.pending);
                if (live && api.busy)
                    parsed.push(live);
            }
            api.setMessages(id, parsed);
        });
    }

    function getMessages(id) {
        return api.messageStore[id] || [];
    }

    function setMessages(id, list) {
        api.messageStore[id] = list;
        api.messageStore = api.messageStore;
        if (id === api.currentSessionId) {
            api.messages = list.slice();
            api.messagesUpdated();
        }
    }

    function joinBlocks(blocks) {
        const keys = Object.keys(blocks || {}).sort((a, b) => Number(a) - Number(b));
        return keys.map(k => blocks[k]).filter(t => t && t.length).join("\n\n");
    }

    function assistantIndex(sessionID, messageID, create) {
        if (!sessionID)
            return -1;
        let list = api.getMessages(sessionID).slice();
        let idx = messageID ? list.findIndex(m => m.role === "assistant" && m.id === messageID) : -1;
        if (idx < 0)
            idx = list.findIndex(m => m.role === "assistant" && m.pending);
        if (idx < 0 && create) {
            list.push({
                id: messageID || "",
                role: "assistant",
                text: "",
                reasoning: "",
                reasoningBlocks: {},
                tools: [],
                blocks: {},
                pending: true,
                time: Date.now()
            });
            idx = list.length - 1;
        }
        if (idx >= 0) {
            list[idx] = Object.assign({}, list[idx]);
            api.setMessages(sessionID, list);
        }
        return idx;
    }

    function mutateAssistant(sessionID, messageID, create, fn) {
        const idx = api.assistantIndex(sessionID, messageID, create);
        if (idx < 0)
            return;
        const list = api.getMessages(sessionID).slice();
        const msg = Object.assign({}, list[idx]);
        fn(msg);
        list[idx] = msg;
        api.setMessages(sessionID, list);
    }

    function findTool(msg, id) {
        msg.tools = (msg.tools || []).slice();
        let tool = msg.tools.find(t => t.id === id);
        if (!tool) {
            tool = { id: id, name: "tool", status: "running", input: "", error: "" };
            msg.tools.push(tool);
        } else {
            tool = Object.assign({}, tool);
            msg.tools[msg.tools.findIndex(t => t.id === id)] = tool;
        }
        return tool;
    }

    function send(text) {
        const trimmed = String(text || "").trim();
        if (!trimmed || !api.currentSessionId)
            return;
        if (trimmed.startsWith("/")) {
            api.runCommand(trimmed);
            return;
        }
        const sid = api.currentSessionId;
        const list = api.getMessages(sid).slice();
        list.push({
            id: "local-user-" + Date.now(),
            role: "user",
            text: trimmed,
            reasoning: "",
            reasoningBlocks: {},
            tools: [],
            blocks: {},
            pending: false,
            time: Date.now()
        });
        list.push({
            id: "",
            role: "assistant",
            text: "",
            reasoning: "",
            reasoningBlocks: {},
            tools: [],
            blocks: {},
            pending: true,
            time: Date.now()
        });
        api.setMessages(sid, list);
        api.setBusy(sid, true);
        api.request("POST", "/api/session/" + encodeURIComponent(sid) + "/prompt", { text: trimmed }, (ok, data) => {
            if (!ok) {
                api.mutateAssistant(sid, "", false, msg => {
                    msg.pending = false;
                    msg.error = (data && data.message) || "Could not send the message";
                });
                api.setBusy(sid, false);
                api.showNotice(msgError(data, "Could not send the message"));
            }
        });
    }

    function runCommand(text) {
        const sid = api.currentSessionId;
        const trimmed = text.trim();
        const parts = trimmed.slice(1).split(/\s+/);
        const name = parts.shift() || "";
        const args = parts.join(" ");
        const list = api.getMessages(sid).slice();
        list.push({
            id: "local-user-" + Date.now(),
            role: "user",
            text: trimmed,
            reasoning: "",
            reasoningBlocks: {},
            tools: [],
            blocks: {},
            pending: false,
            time: Date.now()
        });
        api.setMessages(sid, list);
        api.request("POST", "/api/session/" + encodeURIComponent(sid) + "/command", { name: name, text: args }, (ok, data) => {
            if (!ok)
                api.showNotice(msgError(data, "Unknown command: /" + name));
            else
                api.setBusy(sid, true);
        });
    }

    function msgError(data, fallback) {
        if (!data)
            return fallback;
        return data.message || data.error?.message || fallback;
    }

    function interrupt() {
        if (!api.currentSessionId)
            return;
        api.request("POST", "/api/session/" + encodeURIComponent(api.currentSessionId) + "/interrupt", null, (ok) => {
            if (ok)
                api.setBusy(api.currentSessionId, false);
            else
                api.showNotice("Could not interrupt the session");
        });
    }

    function compact() {
        if (!api.currentSessionId)
            return;
        api.request("POST", "/api/session/" + encodeURIComponent(api.currentSessionId) + "/compact", null, (ok) => {
            if (!ok)
                api.showNotice("Could not compact the session");
        });
    }

    function selectModel(option) {
        if (!api.currentSessionId || !option)
            return;
        const ref = api.modelRef(option.model || option);
        api.request("POST", "/api/session/" + encodeURIComponent(api.currentSessionId) + "/model", { model: ref }, (ok) => {
            if (ok) {
                api.model = Object.assign({}, ref, { name: option.name || option.label || option.id });
                api.apiStateChanged();
            } else {
                api.showNotice("Could not switch the model");
            }
        });
    }

    function selectAgent(id) {
        if (!api.currentSessionId || !id)
            return;
        api.request("POST", "/api/session/" + encodeURIComponent(api.currentSessionId) + "/agent", { agent: id }, (ok) => {
            if (ok) {
                api.agent = id;
                api.apiStateChanged();
            } else {
                api.showNotice("Could not switch the agent");
            }
        });
    }

    function replyPermission(requestID, decision) {
        if (!requestID)
            return;
        const sid = api.currentSessionId;
        api.request("POST", "/api/session/" + encodeURIComponent(sid) + "/permission/" + encodeURIComponent(requestID) + "/reply", { decision: decision }, (ok) => {
            if (ok)
                api.removePermission(requestID);
            else
                api.showNotice("Could not reply to the permission request");
        });
    }

    function removePermission(id) {
        api.pendingPermissions = api.pendingPermissions.filter(p => p.id !== id);
        api.apiStateChanged();
    }

    function setBusy(sessionID, value) {
        if (sessionID === api.currentSessionId) {
            api.busy = value;
            api.apiStateChanged();
        }
        if (!value && sessionID)
            api.loadMessages(sessionID);
    }

    // ------------------------------------------------------------------
    // SSE event stream
    // ------------------------------------------------------------------

    property var eventXhr: null
    property string sseBuffer: ""
    property int sseOffset: 0
    property var seenEvents: ({})

    Timer {
        id: eventRetry
        interval: 1500
        repeat: false
        onTriggered: api.connectEvents(true)
    }

    function disconnectEvents() {
        if (api.eventXhr) {
            try {
                api.eventXhr.abort();
            } catch (e) {}
            api.eventXhr = null;
        }
        api.sseBuffer = "";
        api.sseOffset = 0;
    }

    function connectEvents(force) {
        if (!api.baseUrl || api.status !== "online")
            return;
        if (api.eventXhr && !force)
            return;
        api.disconnectEvents();

        const types = [
            "session.created", "session.deleted", "session.renamed",
            "session.agent.selected", "session.model.selected",
            "session.execution.started", "session.execution.succeeded",
            "session.execution.failed", "session.execution.interrupted",
            "session.text.started", "session.text.delta", "session.text.ended",
            "session.reasoning.started", "session.reasoning.delta", "session.reasoning.ended",
            "session.tool.input.started", "session.tool.input.delta",
            "session.tool.called", "session.tool.success", "session.tool.failed",
            "session.idle", "permission.asked", "permission.replied",
            "session.usage.updated"
        ];
        let url = api.baseUrl + "/api/event";
        types.forEach((t, i) => { url += (i === 0 ? "?" : "&") + "types=" + encodeURIComponent(t); });

        const xhr = new XMLHttpRequest();
        api.eventXhr = xhr;
        xhr.open("GET", url, true);
        if (api.password)
            xhr.setRequestHeader("Authorization", api.authHeader());
        xhr.setRequestHeader("Accept", "text/event-stream");
        xhr.onreadystatechange = () => {
            if (xhr.readyState === 3 || xhr.readyState === 4) {
                const text = xhr.responseText || "";
                if (text.length > api.sseOffset) {
                    const chunk = text.slice(api.sseOffset);
                    api.sseOffset = text.length;
                    api.consumeSse(chunk);
                }
            }
            if (xhr.readyState === 4) {
                if (api.eventXhr === xhr)
                    api.eventXhr = null;
                api.sseBuffer = "";
                api.sseOffset = 0;
                if (api.status === "online")
                    eventRetry.restart();
            }
        };
        xhr.onerror = () => {
            if (api.eventXhr === xhr) {
                api.eventXhr = null;
                eventRetry.restart();
            }
        };
        xhr.send();
    }

    function consumeSse(chunk) {
        api.sseBuffer += chunk.replace(/\r\n/g, "\n");
        let split = api.sseBuffer.indexOf("\n\n");
        while (split >= 0) {
            const block = api.sseBuffer.slice(0, split);
            api.sseBuffer = api.sseBuffer.slice(split + 2);
            let payload = "";
            for (const line of block.split("\n")) {
                if (line.indexOf("data:") === 0)
                    payload += line.slice(5).trim() + "\n";
            }
            if (payload.trim().length) {
                try {
                    const ev = JSON.parse(payload.trim());
                    api.handleEvent(ev);
                } catch (e) {}
            }
            split = api.sseBuffer.indexOf("\n\n");
        }
    }

    function handleEvent(ev) {
        if (!ev || !ev.type)
            return;
        if (ev.id) {
            if (api.seenEvents[ev.id])
                return;
            api.seenEvents[ev.id] = true;
            const keys = Object.keys(api.seenEvents);
            if (keys.length > 1000) {
                for (let i = 0; i < 500; i++)
                    delete api.seenEvents[keys[i]];
            }
        }
        const d = ev.data || {};

        switch (ev.type) {
            case "session.created":
            case "session.deleted":
            case "session.renamed":
                api.refreshSessions();
                break;

            case "session.agent.selected":
                if (d.sessionID === api.currentSessionId && d.agent) {
                    api.agent = d.agent;
                    api.apiStateChanged();
                }
                break;

            case "session.model.selected":
                if (d.sessionID === api.currentSessionId && d.model) {
                    api.model = Object.assign({}, d.model);
                    api.apiStateChanged();
                }
                break;

            case "session.execution.started":
                api.setBusy(d.sessionID, true);
                break;

            case "session.execution.succeeded":
            case "session.execution.interrupted":
                api.setBusy(d.sessionID, false);
                api.refreshSessions();
                break;

            case "session.execution.failed":
                api.setBusy(d.sessionID, false);
                api.showNotice((d.error && d.error.message) || "OpenCode execution failed");
                break;

            case "session.text.started":
                api.setBusy(d.sessionID, true);
                api.mutateAssistant(d.sessionID, d.assistantMessageID, true, msg => {
                    msg.id = d.assistantMessageID;
                    msg.pending = true;
                });
                break;

            case "session.text.delta":
                api.mutateAssistant(d.sessionID, d.assistantMessageID, true, msg => {
                    const ordinal = String(d.ordinal || 0);
                    msg.blocks = Object.assign({}, msg.blocks || {});
                    msg.blocks[ordinal] = (msg.blocks[ordinal] || "") + (d.delta || "");
                    msg.text = api.joinBlocks(msg.blocks);
                    msg.pending = true;
                });
                break;

            case "session.text.ended":
                api.mutateAssistant(d.sessionID, d.assistantMessageID, false, msg => {
                    const ordinal = String(d.ordinal || 0);
                    msg.blocks = Object.assign({}, msg.blocks || {});
                    msg.blocks[ordinal] = d.text || msg.blocks[ordinal] || "";
                    msg.text = api.joinBlocks(msg.blocks);
                });
                break;

            case "session.reasoning.delta":
                api.mutateAssistant(d.sessionID, d.assistantMessageID, true, msg => {
                    const ordinal = String(d.ordinal || 0);
                    msg.reasoningBlocks = Object.assign({}, msg.reasoningBlocks || {});
                    msg.reasoningBlocks[ordinal] = (msg.reasoningBlocks[ordinal] || "") + (d.delta || "");
                    msg.reasoning = api.joinBlocks(msg.reasoningBlocks);
                });
                break;

            case "session.reasoning.ended":
                api.mutateAssistant(d.sessionID, d.assistantMessageID, false, msg => {
                    const ordinal = String(d.ordinal || 0);
                    msg.reasoningBlocks = Object.assign({}, msg.reasoningBlocks || {});
                    msg.reasoningBlocks[ordinal] = d.text || msg.reasoningBlocks[ordinal] || "";
                    msg.reasoning = api.joinBlocks(msg.reasoningBlocks);
                });
                break;

            case "session.tool.input.started":
                api.mutateAssistant(d.sessionID, d.assistantMessageID, true, msg => {
                    const tool = api.findTool(msg, d.id);
                    tool.name = d.name || "tool";
                    tool.status = "streaming";
                });
                break;

            case "session.tool.input.delta":
                api.mutateAssistant(d.sessionID, d.assistantMessageID, true, msg => {
                    const tool = api.findTool(msg, d.id);
                    tool.input = (tool.input || "") + (d.delta || "");
                });
                break;

            case "session.tool.called":
                api.mutateAssistant(d.sessionID, d.assistantMessageID, true, msg => {
                    const tool = api.findTool(msg, d.id);
                    tool.status = "running";
                    if (d.input)
                        tool.input = typeof d.input === "string" ? d.input : JSON.stringify(d.input);
                });
                break;

            case "session.tool.success":
                api.mutateAssistant(d.sessionID, d.assistantMessageID, true, msg => {
                    const tool = api.findTool(msg, d.id);
                    tool.status = "completed";
                });
                break;

            case "session.tool.failed":
                api.mutateAssistant(d.sessionID, d.assistantMessageID, true, msg => {
                    const tool = api.findTool(msg, d.id);
                    tool.status = "error";
                    tool.error = (d.error && d.error.message) || "Tool failed";
                });
                break;

            case "session.idle":
                api.setBusy(d.sessionID, false);
                api.refreshSessions();
                break;

            case "permission.asked":
                if (d.sessionID === api.currentSessionId) {
                    api.pendingPermissions = api.pendingPermissions.filter(p => p.id !== d.id).concat([d]);
                    api.apiStateChanged();
                }
                break;

            case "permission.replied":
                if (d.sessionID === api.currentSessionId)
                    api.removePermission(d.requestID);
                break;

            case "session.usage.updated":
                if (d.sessionID === api.currentSessionId) {
                    api.usage = { cost: d.cost, tokens: d.tokens };
                    api.apiStateChanged();
                }
                break;
        }
    }
}
