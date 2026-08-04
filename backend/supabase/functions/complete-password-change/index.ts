import { serve } from "https://deno.land/std@0.168.0/http/server.ts"
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2'

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
}

// Changes the CALLER'S OWN password and clears the must_change_password flag
// in the same server-side operation.
//
// Why this exists: the flag used to live only in user_metadata, which is
// client-writable — any user could call updateUser({data: {...}}) and clear
// their own forced-password-change without ever changing the password. The
// authoritative flag now lives in app_metadata, which only the service role
// can write, and the only way to clear it is to actually change the password
// through this function.
//
// It acts strictly on the authenticated caller (user.id comes from the
// verified JWT, never from the request body), so it grants no privilege.
serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders })
  }

  try {
    const supabaseAdmin = createClient(
      Deno.env.get('SUPABASE_URL') ?? '',
      Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '',
      { auth: { autoRefreshToken: false, persistSession: false } }
    )

    const authHeader = req.headers.get('Authorization')
    if (!authHeader) {
      return new Response(
        JSON.stringify({ error: 'Missing authorization' }),
        { status: 401, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
      )
    }

    const token = authHeader.replace('Bearer ', '')
    const supabaseClient = createClient(
      Deno.env.get('SUPABASE_URL') ?? '',
      Deno.env.get('SUPABASE_ANON_KEY') ?? ''
    )

    const { data: { user }, error: userError } = await supabaseClient.auth.getUser(token)
    if (userError || !user) {
      return new Response(
        JSON.stringify({ error: 'Unauthorized' }),
        { status: 401, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
      )
    }

    const { new_password } = await req.json()
    if (!new_password || typeof new_password !== 'string' || new_password.length < 6) {
      return new Response(
        JSON.stringify({ error: 'Lozinka mora imati najmanje 6 znakova' }),
        { status: 400, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
      )
    }

    // Password change and flag clear happen together, against the caller's own
    // id. user_metadata is cleared too so that older app builds — which still
    // read the flag from there — see a consistent state.
    const { error: updateError } = await supabaseAdmin.auth.admin.updateUserById(
      user.id,
      {
        password: new_password,
        app_metadata: { ...(user.app_metadata ?? {}), must_change_password: false },
        user_metadata: { ...(user.user_metadata ?? {}), must_change_password: false },
      }
    )

    if (updateError) {
      console.error('Password change error:', updateError.message)
      return new Response(
        JSON.stringify({ error: updateError.message }),
        { status: 400, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
      )
    }

    return new Response(
      JSON.stringify({ success: true }),
      { status: 200, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
    )
  } catch (error) {
    console.error('Unexpected error:', error)
    return new Response(
      JSON.stringify({ error: 'Unexpected error' }),
      { status: 500, headers: { ...corsHeaders, 'Content-Type': 'application/json' } }
    )
  }
})
