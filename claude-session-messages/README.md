# Sending a message from one Claude Desktop session to another

I used to ask one Claude session to write its findings to a Markdown file, switch to the other session and ask it to read the file. In June 2026 I discovered I could ask the first session to deliver the message directly.

I didn't even have to remember what I'd called the other session. For example, I could describe the conversation and include the update in the same prompt.

> Find the session where we discussed the missing assets. Tell it that the CSS loads now, but the font still returns a 404. Ask it to check the font URL in the generated CSS.

Claude Desktop had a built-in MCP server called `ccd_session_mgmt`. If I knew the session name, Claude could use `list_sessions` to find its ID. For a request like the one above, it could use `search_session_transcripts` to find the conversation by topic, then call `send_message` with the destination ID and the message.

The detail worth remembering was to keep the **sending session in Ask mode**. I used `Shift+Tab` to cycle modes. Once I approved the send, the message appeared as a new turn in the receiving session, labeled with the sender. That session already had the history of the bug, so all it needed was the new observation.

Those tool names and permission controls describe the desktop app I used at the time. For messages originating outside Claude, I later tried [sending a message to Claude Desktop from a script](../../08/claude-external-messages/README.md).
