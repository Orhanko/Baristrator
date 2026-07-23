import { serve } from "https://deno.land/std@0.168.0/http/server.ts"
import { createClient } from "https://esm.sh/@supabase/supabase-js@2"

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
}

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

    const { user_id, venue_id, membership_id } = await req.json()

    if (!user_id || !venue_id) {
      return new Response(
        JSON.stringify({ error: "Missing required fields: user_id, venue_id" }),
        {
          status: 400,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        },
      )
    }

    const [membershipResult, adminResult] = await Promise.all([
      supabaseAdmin
        .from("memberships")
        .select("id")
        .eq("user_id", user.id)
        .eq("venue_id", venue_id)
        .eq("role", "manager")
        .eq("active", true)
        .maybeSingle(),
      supabaseAdmin
        .from("system_admins")
        .select("id")
        .eq("user_id", user.id)
        .maybeSingle(),
    ])

    const { data: membershipCheck, error: membershipCheckError } =
      membershipResult
    const { data: adminCheck } = adminResult

    if (membershipCheckError) {
      console.error("Membership check error:", membershipCheckError)
      return new Response(
        JSON.stringify({ error: membershipCheckError.message }),
        {
          status: 400,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        },
      )
    }

    const isManager = !!membershipCheck
    const isSystemAdmin = !!adminCheck
    if (!isManager && !isSystemAdmin) {
      return new Response(
        JSON.stringify({
          error: "Only managers of this venue or system admins can delete managers",
        }),
        {
          status: 403,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        },
      )
    }

    // Managers cannot delete themselves
    if (!isSystemAdmin && user_id === user.id) {
      return new Response(
        JSON.stringify({ error: "You cannot delete your own manager account" }),
        {
          status: 403,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        },
      )
    }

    // Verify target is an active manager at this venue
    const { data: targetManager, error: targetError } = await supabaseAdmin
      .from("memberships")
      .select("id")
      .eq("user_id", user_id)
      .eq("venue_id", venue_id)
      .eq("role", "manager")
      .eq("active", true)
      .maybeSingle()

    if (targetError) {
      console.error("Target manager check error:", targetError)
      return new Response(
        JSON.stringify({ error: targetError.message }),
        {
          status: 400,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        },
      )
    }

    if (!targetManager) {
      return new Response(
        JSON.stringify({ error: "Target user is not an active manager at this venue" }),
        {
          status: 404,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        },
      )
    }

    // Block removing the last manager unless caller is system admin
    if (!isSystemAdmin) {
      const { count, error: countError } = await supabaseAdmin
        .from("memberships")
        .select("id", { count: "exact", head: true })
        .eq("venue_id", venue_id)
        .eq("role", "manager")
        .eq("active", true)

      if (countError) {
        console.error("Manager count error:", countError)
        return new Response(
          JSON.stringify({ error: countError.message }),
          {
            status: 400,
            headers: { ...corsHeaders, "Content-Type": "application/json" },
          },
        )
      }

      if ((count ?? 0) <= 1) {
        return new Response(
          JSON.stringify({ error: "Cannot delete the only manager of this venue" }),
          {
            status: 403,
            headers: { ...corsHeaders, "Content-Type": "application/json" },
          },
        )
      }
    }

    // Block if target has an active shift at this venue
    const { data: activeShift } = await supabaseAdmin
      .from("shifts")
      .select("id")
      .eq("venue_id", venue_id)
      .eq("status", "in_progress")
      .eq("opened_by_user_id", user_id)
      .maybeSingle()

    if (activeShift) {
      return new Response(
        JSON.stringify({
          error: "Cannot delete a manager while their shift is active",
        }),
        {
          status: 400,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        },
      )
    }

    // Delete membership(s) for this manager at this venue
    const { error: membershipDeleteError } = await supabaseAdmin
      .from("memberships")
      .delete()
      .match({
        user_id,
        venue_id,
        ...(membership_id ? { id: membership_id } : {}),
      })

    if (membershipDeleteError) {
      console.error("Membership delete error:", membershipDeleteError)
      return new Response(
        JSON.stringify({ error: membershipDeleteError.message }),
        {
          status: 400,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        },
      )
    }

    // Null out FK references to this user
    await supabaseAdmin
      .from("shifts")
      .update({ opened_by_user_id: null })
      .eq("opened_by_user_id", user_id)
    await supabaseAdmin
      .from("memberships")
      .update({ invited_by: null })
      .eq("invited_by", user_id)

    // Delete the auth user
    const { error: authDeleteError } = await supabaseAdmin.auth.admin
      .deleteUser(user_id)

    if (authDeleteError) {
      console.error("Auth delete error:", authDeleteError)
      return new Response(
        JSON.stringify({ error: authDeleteError.message }),
        {
          status: 400,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        },
      )
    }

    return new Response(
      JSON.stringify({ success: true, user_id, venue_id }),
      {
        status: 200,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      },
    )
  } catch (error) {
    console.error("Function error:", error)
    return new Response(
      JSON.stringify({ error: (error as Error).message }),
      {
        status: 500,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      },
    )
  }
})
