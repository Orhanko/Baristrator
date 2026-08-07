import { serve } from "https://deno.land/std@0.168.0/http/server.ts"
import { createClient } from "https://esm.sh/@supabase/supabase-js@2"

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
}

const delay = (ms: number) => new Promise((resolve) => setTimeout(resolve, ms))

const json = (body: unknown, status: number) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  })

// Status-code convention, applied uniformly below. The Flutter client keys off
// `code`, never the status, so these exist for operators rather than for the
// app: a status that lies is a fault that goes unnoticed in error dashboards.
//
//   400  the caller sent something wrong and can fix it (missing_password)
//   401  not authenticated, or the password did not verify
//   403  authenticated and refused on policy (system_admin_forbidden)
//   409  a real conflict the caller can clear (active_shift_own/_venue)
//   500  a server-side fault on a well-formed request (delete_failed,
//        preview_failed) -- EVERY such site, without exception. These were
//        originally 400s; a 4xx files an infrastructure fault as client error
//        and under-reports it. Mixing the two across paths that return the same
//        `code` is worse still, because the dashboards then split one fault
//        across two buckets.
const fail = (code: string, error: string, status: number, detail?: string) =>
  json({ error, code, ...(detail ? { detail } : {}) }, status)

serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders })
  }

  try {
    const supabaseAdmin = createClient(
      Deno.env.get("SUPABASE_URL") ?? "",
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "",
      {
        auth: { autoRefreshToken: false, persistSession: false },
        global: {
          headers: {
            Authorization: `Bearer ${Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")}`,
          },
        },
      },
    )

    const authHeader = req.headers.get("Authorization")
    if (!authHeader) {
      return fail("unauthorized", "Missing authorization", 401)
    }

    const token = authHeader.replace("Bearer ", "")
    const supabaseClient = createClient(
      Deno.env.get("SUPABASE_URL") ?? "",
      Deno.env.get("SUPABASE_ANON_KEY") ?? "",
    )

    const { data: { user }, error: userError } = await supabaseClient.auth
      .getUser(token)

    if (userError || !user || !user.email) {
      return fail("unauthorized", "Unauthorized", 401)
    }

    // req.json() throws on an empty or malformed body. Letting that reach the
    // outer catch would answer a missing password with delete_failed/500, which
    // the client maps to a generic failure instead of "enter your password".
    let body: unknown
    try {
      body = await req.json()
    } catch {
      return fail("missing_password", "Missing required field: password", 400)
    }

    const password = (body as { password?: unknown } | null)?.password
    if (!password || typeof password !== "string") {
      return fail("missing_password", "Missing required field: password", 400)
    }

    // System admins are out of scope: they are not self-service creatable, and
    // removing one could orphan the platform.
    //
    // The error is checked, not discarded. This guard has the opposite polarity
    // to the one in delete-venue: there, "no row" means refuse, so a failed
    // query fails closed. Here "no row" means proceed to an irreversible
    // deletion, so swallowing the error would let a transport blip disarm the
    // only thing protecting a platform admin's account.
    const { data: adminCheck, error: adminCheckError } = await supabaseAdmin
      .from("system_admins")
      .select("id")
      .eq("user_id", user.id)
      .maybeSingle()

    if (adminCheckError) {
      console.error("System admin check error:", adminCheckError)
      return fail("delete_failed", adminCheckError.message, 500)
    }

    if (adminCheck) {
      return fail(
        "system_admin_forbidden",
        "System administrator accounts cannot be self-deleted",
        403,
      )
    }

    // Re-verify the password. A separate client is used so the throwaway
    // session this creates never touches the caller's real session.
    const verifyClient = createClient(
      Deno.env.get("SUPABASE_URL") ?? "",
      Deno.env.get("SUPABASE_ANON_KEY") ?? "",
      { auth: { autoRefreshToken: false, persistSession: false } },
    )

    const { error: passwordError } = await verifyClient.auth
      .signInWithPassword({ email: user.email, password })

    if (passwordError) {
      return fail("invalid_password", "Password is not correct", 401)
    }

    // Advisory pre-check. It exists only so employees are not logged out for a
    // deletion that was never going to succeed; the binding checks run again
    // inside delete_own_account_data's transaction.
    const { data: preview, error: previewError } = await supabaseAdmin
      .rpc("account_deletion_preview_for", { p_user_id: user.id })

    if (previewError) {
      console.error("Preview error:", previewError)
      return fail("preview_failed", previewError.message, 500)
    }

    const blockers = (preview?.blockers ?? []) as Array<
      { code: string; venue_name?: string; shift_holder?: string }
    >
    if (blockers.length > 0) {
      const b = blockers[0]
      return fail(
        b.code,
        "Deletion is blocked by an open shift",
        409,
        b.shift_holder ?? b.venue_name,
      )
    }

    // Venue-cascade case only: warn the other venue users before their data
    // disappears. This cannot move after the delete — employee_logout_signals
    // .venue_id cascades from venues, so the insert would fail on a missing
    // foreign key — and it cannot join the transaction, because rows are
    // invisible to other clients until commit. Same ordering as delete-venue.
    const cascadeVenueIds = ((preview?.venues ?? []) as Array<{ id: string }>)
      .map((v) => v.id)

    //
    // Both errors below abort rather than being logged and stepped over, the
    // same way delete-venue treats them. A swallowed failure here means the
    // venue is destroyed with its employees never warned — the exact outcome
    // this block exists to prevent — and nothing downstream would notice.
    if (cascadeVenueIds.length > 0) {
      const { data: others, error: othersError } = await supabaseAdmin
        .from("memberships")
        .select("user_id, venue_id")
        .in("venue_id", cascadeVenueIds)
        .neq("user_id", user.id)

      if (othersError) {
        console.error("Memberships fetch error:", othersError)
        return fail("delete_failed", othersError.message, 500)
      }

      const signals = (others ?? [])
        .filter((m) => m.user_id)
        .map((m) => ({ user_id: m.user_id, venue_id: m.venue_id }))

      if (signals.length > 0) {
        const { error: signalError } = await supabaseAdmin
          .from("employee_logout_signals").insert(signals)

        if (signalError) {
          console.error("Logout signals insert error:", signalError)
          return fail("delete_failed", signalError.message, 500)
        }

        await delay(2000)
      }
    }

    const { data: result, error: deleteError } = await supabaseAdmin
      .rpc("delete_own_account_data", { p_user_id: user.id })

    if (deleteError) {
      console.error("Delete RPC error:", deleteError)
      const code = deleteError.message?.trim()
      if (code === "active_shift_own" || code === "active_shift_venue") {
        return fail(
          code,
          "Deletion is blocked by an open shift",
          409,
          deleteError.details ?? undefined,
        )
      }
      // Anything other than the two open-shift codes above is unexpected, and
      // therefore a server fault rather than something the caller can act on.
      return fail("delete_failed", deleteError.message, 500)
    }

    // Auth deletion cannot join the transaction. The caller goes LAST so that a
    // failure partway through leaves them able to log in and retry rather than
    // locked out of a half-deleted account. Re-running the function is safe.
    //
    // A swept member failing here is NOT retryable in the same way: their
    // memberships went with the venue, so a second run classifies as mode
    // 'self' and never looks at them again. delete_own_account_data() clears
    // the three foreign keys that could cause it (for every swept id, not just
    // the caller's), so this should not fire — and if it ever does, the ids are
    // reported rather than quietly dropped, because nothing else will find them.
    const orphanedAuthUserIds: string[] = []
    for (const id of (result.auth_user_ids_to_delete ?? []) as string[]) {
      const { error } = await supabaseAdmin.auth.admin.deleteUser(id)
      if (error) {
        console.error(`Auth delete failed for ${id}:`, error)
        orphanedAuthUserIds.push(id)
      }
    }

    const { error: selfDeleteError } = await supabaseAdmin.auth.admin
      .deleteUser(result.self_user_id as string)

    if (selfDeleteError) {
      console.error("Self auth delete error:", selfDeleteError)
      return fail("delete_failed", selfDeleteError.message, 500)
    }

    // The caller's own deletion did succeed, so this stays 200 and success:
    // true — failing the request would tell them their account is still there
    // when it is not, and send them into a retry that does nothing. The extra
    // field is only present when something actually went wrong.
    return json({
      success: true,
      mode: result.mode,
      ...(orphanedAuthUserIds.length > 0
        ? { orphaned_auth_user_ids: orphanedAuthUserIds }
        : {}),
    }, 200)
  } catch (error) {
    console.error("Function error:", error)
    return fail("delete_failed", (error as Error).message, 500)
  }
})
