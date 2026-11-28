import { useState, useEffect, useRef } from 'react';
import { API_BASE, getAuthToken } from '../api/client';

export function useEmergencyReceiver() {
  const [incomingCall, setIncomingCall] = useState<any | null>(null);
  const [isReceivingCall, setIsReceivingCall] = useState<boolean>(false);
  const isHandlingCallRef = useRef<boolean>(false);

  useEffect(() => {
    let timer: any = null;

    const getPollMs = () => {
      try {
        const secs = Number(localStorage.getItem('perf_emergency_poll_seconds') || 8);
        if (Number.isFinite(secs) && secs >= 3 && secs <= 60) {
          return secs * 1000;
        }
      } catch {}
      return 8000;
    };

    const poll = async () => {
      if (isHandlingCallRef.current) return;
      if (typeof document !== 'undefined' && document.hidden) return;
      if (!getAuthToken()) return;

      try {
        const res = await fetch(`${API_BASE}/emergency-call/poll?target=all`);
        if (!res.ok) return;
        const data = await res.json();
        if (data.has_call && data.call && data.call.status === 'ringing') {
          let currentUserId: any = null;
          try {
            const u = JSON.parse(localStorage.getItem('user') || '{}');
            currentUserId = u.id;
          } catch {}

          if (data.call.caller_id !== currentUserId) {
            isHandlingCallRef.current = true;
            setIncomingCall(data.call);
            setIsReceivingCall(true);
          }
        }
      } catch {}
    };

    const handleVisibilityChange = () => {
      if (typeof document !== 'undefined' && !document.hidden) {
        poll();
      }
    };

    timer = setInterval(poll, getPollMs());
    if (typeof document !== 'undefined') {
      document.addEventListener('visibilitychange', handleVisibilityChange);
    }

    return () => {
      if (timer) clearInterval(timer);
      if (typeof document !== 'undefined') {
        document.removeEventListener('visibilitychange', handleVisibilityChange);
      }
    };
  }, []);

  const dismissCall = () => {
    setIsReceivingCall(false);
    setIncomingCall(null);
    isHandlingCallRef.current = false;
  };

  return {
    incomingCall,
    isReceivingCall,
    dismissCall
  };
}
