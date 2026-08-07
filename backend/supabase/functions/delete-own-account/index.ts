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

    const { password } = await req.json()
    if (!password || typeof password !== "string") {
      return fail("missing_password", "Missing required field: password", 400)
    }

    // System admins are out of scope: they are not self-service creatable, and
    // removing one could orphan the platform.
    const { data: adminCheck } = await supabaseAdmin
      .from("system_admins")
      .select("id")
      .eq("user_id", user.id)
      .maybeSingle()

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
      return fail("preview_failed", previewError.message, 400)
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

    if (cascadeVenueIds.length > 0) {
      const { data: others } = await supabaseAdmin
        .from("memberships")
        .select("user_id, venue_id")
        .in("venue_id", cascadeVenueIds)
        .neq("user_id", user.id)

      const signals = (others ?? [])
        .filter((m) => m.user_id)
        .map((m) => ({ user_id: m.user_id, venue_id: m.venue_id }))

      if (signals.length > 0) {
        await supabaseAdmin.from("employee_logout_signals").insert(signals)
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
      return fail("delete_failed", deleteError.message, 400)
    }

    // Auth deletion cannot join the transaction. The caller goes LAST so that a
    // failure partway through leaves them able to log in and retry rather than
    // locked out of a half-deleted account. Re-running the function is safe.
    for (const id of (result.auth_user_ids_to_delete ?? []) as string[]) {
      const { error } = await supabaseAdmin.auth.admin.deleteUser(id)
      if (error) console.error(`Auth delete failed for ${id}:`, error)
    }

    const { error: selfDeleteError } = await supabaseAdmin.auth.admin
      .deleteUser(result.self_user_id as string)

    if (selfDeleteError) {
      console.error("Self auth delete error:", selfDeleteError)
      return fail("delete_failed", selfDeleteError.message, 400)
    }

    return json({ success: true, mode: result.mode }, 200)
  } catch (error) {
    console.error("Function error:", error)
    return fail("delete_failed", (error as Error).message, 500)
  }
})
