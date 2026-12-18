# Check the MCP results independently of the model's answer.
def snapshot($checked):
  .tool == "agentgateway_browser_snapshot" and
  any(.state.output | split("\n")[];
    contains("checkbox \"Approve request\"") and (contains("[checked]") == $checked));

[.[] | select(.type == "tool_use") | .part |
  select(.state.status == "completed" and (.tool | startswith("agentgateway_")))] as $calls |
($calls[] | .tool, .state.output),
(.[] | select(.type == "text") | .part.text),
if any(.[]; .type == "error") then
  error("OpenCode failed. Check your model configuration.")
elif ($calls[0] | snapshot(false)) and
    ($user == "reader" or
      (any($calls[]; .tool == "agentgateway_browser_click") and ($calls[-1] | snapshot(true)))) then
  "PASS OpenCode demonstrated \($user) access through agentgateway"
else
  error("OpenCode did not demonstrate the expected checkbox state for " + $user)
end
