--!strict
local Animation = {}

-- Plays one action on an existing replicated Animator. The track cleans up once faded out.
function Animation.Play(character: Model, id: string, priority: Enum.AnimationPriority?): AnimationTrack?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local animator = if humanoid then humanoid:FindFirstChildOfClass("Animator") else nil
	if
		not animator
		or not character:IsDescendantOf(workspace)
		or not string.match(id, "^rbxassetid://%d+$")
	then
		return nil
	end
	local clip = Instance.new("Animation")
	clip.AnimationId = id
	local ok, track = pcall(function()
		return animator:LoadAnimation(clip)
	end)
	clip:Destroy()
	if not ok then
		return nil
	end
	track.Priority = priority or Enum.AnimationPriority.Action
	track.Looped = false
	track.Ended:Once(function()
		track:Destroy()
	end)
	track:Play(0.08)
	return track
end

return Animation
