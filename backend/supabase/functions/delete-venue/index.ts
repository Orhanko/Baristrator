import { serve } from "https://deno.land/std@0.168.0/http/server.ts"
import { createClient } from "https://esm.sh/@supabase/supabase-js@2"

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
}

const delay = (ms: number) => new Promise((resolve) => setTimeout(resolve, ms))

serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders })
  }

  try {
    const supabaseAdmin = createClient(
      Deno.env.get("SUPABASE_URL") ?? "",
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "",
      {
        auth: {
          autoRefreshToken: false,
          persistSession: false,
        },
        global: {
          headers: {
            Authorization: `Bearer ${Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")}`,
          },
        },
      },
    )

    const authHeader = req.headers.get("Authorization")
    if (!authHeader) {
      return new Response(
        JSON.stringify({ error: "Missing authorization" }),
        {
          status: 401,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        },
      )
    }

    const token = authHeader.replace("Bearer ", "")
    const supabaseClient = createClient(
      Deno.env.get("SUPABASE_URL") ?? "",
      Deno.env.get("SUPABASE_ANON_KEY") ?? "",
    )

    const {
      data: { user },
      error: userError,
    } = await supabaseClient.auth.getUser(token)

    if (userError || !user) {
      return new Response(JSON.stringify({ error: "Unauthorized" }), {
        status: 401,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      })
    }

    const { data: adminCheck } = await supabaseAdmin
      .from("system_admins")
      .select("id")
      .eq("user_id", user.id)
      .maybeSingle()

    if (!adminCheck) {
      return new Response(
        JSON.stringify({
          error: "Only system administrators can delete venues",
        }),
        {
          status: 403,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        },
      )
    }

    const { venue_id } = await req.json()

    if (!venue_id) {
      return new Response(
        JSON.stringify({ error: "Missing required field: venue_id" }),
        {
          status: 400,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        },
      )
    }

    // Fetch all memberships for this venue to determine which users to log out
    const { data: memberships, error: membershipsError } = await supabaseAdmin
      .from("memberships")
      .select("user_id")
      .eq("venue_id", venue_id)

    if (membershipsError) {
      console.error("Memberships fetch error:", membershipsError)
      return new Response(
        JSON.stringify({ error: membershipsError.message }),
        {
          status: 400,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        },
      )
    }

    const uniqueUserIds = Array.from(
      new Set(
        (memberships ?? [])
          .map((m) => m.user_id)
          .filter((id): id is string => typeof id === "string"),
      ),
    )

    // Signal logouts for all venue users (managers and employees)
    if (uniqueUserIds.length > 0) {
      const logoutRows = uniqueUserIds.map((uid) => ({
        user_id: uid,
        venue_id,
      }))

      const { error: logoutError } = await supabaseAdmin
        .from("employee_logout_signals")
        .insert(logoutRows)

      if (logoutError) {
        console.error("Logout signals insert error:", logoutError)
        return new Response(
          JSON.stringify({ error: logoutError.message }),
          {
            status: 400,
            headers: { ...corsHeaders, "Content-Type": "application/json" },
          },
        )
      }

      // Give clients time to receive the logout signal and show dialogs
      await delay(2000)
    }

    // Delete the venue and all tenant data via ON DELETE CASCADE
    const { error: venueDeleteError } = await supabaseAdmin
      .from("venues")
      .delete()
      .eq("id", venue_id)

    if (venueDeleteError) {
      console.error("Venue delete error:", venueDeleteError)
      return new Response(
        JSON.stringify({ error: venueDeleteError.message }),
        {
          status: 400,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        },
      )
    }

    // Now delete auth users for all memberships that belonged to this venue.
    // This removes their Baristrator account entirely.
    for (const userId of uniqueUserIds) {
      // Null out FK references to this user so auth.users delete can succeed
      await supabaseAdmin
        .from("shifts")
        .update({ opened_by_user_id: null })
        .eq("opened_by_user_id", userId)

      await supabaseAdmin
        .from("memberships")
        .update({ invited_by: null })
        .eq("invited_by", userId)

      const { error: authDeleteError } = await supabaseAdmin.auth.admin
        .deleteUser(userId)

      if (authDeleteError) {
        console.error("Auth delete error for user", userId, authDeleteError)
        return new Response(
          JSON.stringify({ error: authDeleteError.message }),
          {
            status: 400,
            headers: { ...corsHeaders, "Content-Type": "application/json" },
          },
        )
      }
    }

    return new Response(
      JSON.stringify({
        success: true,
        venue_id,
        deleted_user_ids: uniqueUserIds,
      }),
      {
        status: 200,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      },
    )
  } catch (error) {
    console.error("delete-venue function error:", error)
    return new Response(
      JSON.stringify({ error: (error as Error).message }),
      {
        status: 500,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      },
    )
  }
})

