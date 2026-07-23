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

    const { user_id, venue_id } = await req.json()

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
          error: "Only managers of this venue or system admins can log out employees",
        }),
        {
          status: 403,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        },
      )
    }

    const { error: insertError } = await supabaseAdmin
      .from("employee_logout_signals")
      .insert({ user_id, venue_id })

    if (insertError) {
      console.error("Insert error:", insertError)
      return new Response(
        JSON.stringify({ error: insertError.message }),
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
