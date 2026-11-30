.pragma library

// How safe the edits are, apart from its looks: the steps they go through for this kind of
// project, the step they have reached, and the icon, colour and words for it. The top bar's
// icon and the save popover both show it.
//
// `s` is {status, unsaved, remoteNote, hasRemote, branch, autosavedAt, statusText, error,
// notice} from the workspace and its scribe (error: the scribe's last state, notice: what the
// last commit could not do). Tones: "" (on its way), "success" (as safe as this project allows),
// "accent" (news), "warning" (needs you), "danger" (failed).

function steps(s) {
    const branch = s.branch
    const edit = { key: "edit", icon: "pencil", label: "Edited",
                   detail: "Your typing is in PeerType. It's written to the files a moment after you pause." }
    if (s.status === "local")
        return [edit, { key: "saved", icon: "circleCheck", label: "Saved",
                        detail: "Written to the files on disk. This folder isn't a git repository, so that's all there is." }]
    const all = [edit,
        { key: "saved", icon: "deviceFloppy", label: "Saved",
          detail: "Written to the files on disk. Other programs see it, but git hasn't recorded it yet." },
        { key: "auto", icon: "clockCheck", label: "Safety copy",
          detail: "Recorded in git on peertype/live/" + branch + ", a branch PeerType keeps so that nothing is lost if the app stops. Your own branch doesn't change." },
        { key: "commit", icon: "gitCommit", label: "Committed",
          detail: "Recorded on " + branch + " as commits, one per author: a real step in the project's history."
                  + (s.hasRemote ? "" : " This repository has no remote, so this is as far as it goes.") }]
    if (s.hasRemote)
        all.push({ key: "push", icon: "cloudCheck", label: "Pushed",
                   detail: "Sent to origin/" + branch + ", where your collaborators and other computers can get it." })
    return all
}

// The step reached (an index into steps(s)), and how it shows: {at, icon, tone, title, detail}.
function describe(s) {
    const list = steps(s)
    const last = list.length - 1
    const commit = list.findIndex(step => step.key === "commit")
    const time = s.statusText.replace(/^\D*/, "")
    if (s.status === "local")
        return s.unsaved ? plain(list, 0) : best(list, last, "")
    if (s.status === "conflicts")
        return { at: commit, icon: "gitMerge", tone: "warning", title: s.statusText,
                 detail: "Resolve them first: committing waits for them." }
    if (s.status === "failed")
        return { at: last, icon: "cloudX", tone: "danger", title: s.hasRemote ? "Push failed" : "Commit failed",
                 detail: reason(s.error) + "Your edits are safe in the files and the safety copy." }
    if (s.status === "pushing")
        return { at: commit, icon: "cloudUpload", tone: "", title: s.hasRemote ? "Pushing…" : "Committing…",
                 detail: s.hasRemote ? "Committing and sending your edits to origin/" + s.branch + "."
                                     : "Committing your edits on " + s.branch + "." }
    if (s.unsaved)
        return plain(list, 0)
    const at = s.status === "unpushed" ? 1 : s.status === "autosaved" ? 2 : last
    if (s.remoteNote !== "")
        return { at: at, icon: "cloudDownload", tone: "accent", title: "New on the remote", detail: s.remoteNote }
    if (at === last) {
        const look = best(list, last, time)
        if (s.notice)
            look.detail = s.notice
        return look
    }
    const look = plain(list, at)
    if (at === 2 && s.autosavedAt !== "")
        look.title = "Safety copy at " + s.autosavedAt
    return look
}

// The reason a commit or push failed, as a sentence ending in a space, from the scribe's state
// ("Push failed: git push origin failed (1): remote: error: …"): git's own words, its noise out.
function reason(error) {
    if (!error)
        return ""
    let text = String(error).replace(/^(Push|Commit) failed:\s*/, "")
    text = text.replace(/git push \S+ failed \(\d+\):\s*/, "").replace(/\bremote:\s*/g, "")
        .replace(/\berror:\s*/g, "").replace(/\s+/g, " ").trim()
    if (text === "")
        return ""
    if (text.length > 200)
        text = text.slice(0, 199) + "…"
    return text.charAt(0).toUpperCase() + text.slice(1) + (/[.!?]$/.test(text) ? " " : ". ")
}

function plain(list, at) {
    return { at: at, icon: list[at].icon, tone: "", title: list[at].label, detail: list[at].detail }
}
function best(list, at, time) {
    const look = plain(list, at)
    look.tone = "success"
    if (time !== "")
        look.title += " at " + time
    return look
}
