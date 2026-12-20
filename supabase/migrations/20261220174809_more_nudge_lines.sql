-- More ready-made nudge lines: the app now offers them in a menu. Same rules as before.

create or replace function private.nudge_line(p_key text)
returns text language sql immutable set search_path = '' as $$
  select case p_key
    when 'membership' then 'your gym membership misses you 🥲'
    when 'dinner' then 'the dinner bill is getting closer 🍽️'
    when 'sneakers' then 'your sneakers filed a missing person report 👟'
    when 'treadmill' then 'even the treadmill is asking about you'
    when 'losers' then 'we''re saving you a seat at the losers'' table 😂'
    when 'now' then 'gym. Now. No excuses 💪'
    when 'couch' then 'the couch called, it wants a break from you 🛋️'
    when 'wallet' then 'your wallet is getting nervous 💸'
    when 'ghost' then 'are you a ghost? Nobody''s seen you at the gym 👻'
    when 'rain' then 'it doesn''t rain inside the gym ☔'
    when 'proof' then 'we need proof you still exist 📸'
    when 'mirror' then 'the gym mirror forgot your face 🪞'
    when 'crown' then 'the crown isn''t going to win itself 👑'
    when 'snail' then 'a snail just passed you in the standings 🐌'
    when 'series' then 'your series can wait, the gym can''t 📺'
    when 'clock' then 'the week isn''t over yet. Move it ⏳'
    when 'believe' then 'we believe in you. A little. Go 🙌'
    when 'grandma' then 'my grandma has more visits than you 👵'
    when 'bag' then 'your gym bag is collecting dust 🎒'
    when 'alarm' then 'set an alarm. Any alarm ⏰'
  end;
$$;

revoke execute on function private.nudge_line(text) from public, anon, authenticated;
