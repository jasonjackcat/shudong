package chat.fluffy.fluffychat

import android.app.Application

// Wumii: installs the crash catcher as soon as the app process starts, also
// when it was started in the background (for example by a push message).
class WumiiApplication : Application() {
    override fun onCreate() {
        super.onCreate()
        MainActivity.installCrashCatcher(this)
        clearStaleCalls()
    }

    // Wumii: flutter_callkit_incoming keeps its list of calls in shared
    // preferences. A call cannot outlive the app process (it is a Telecom
    // call of this process), so anything still listed when the process
    // starts was left behind by a crash or a forced stop, and the app used
    // to rejoin it on the next start (an empty call on the other side).
    private fun clearStaleCalls() {
        try {
            getSharedPreferences("flutter_callkit_incoming", MODE_PRIVATE)
                .edit()
                .remove("ACTIVE_CALLS")
                .apply()
        } catch (_: Exception) {
        }
    }
}
