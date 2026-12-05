package chat.fluffy.fluffychat

import android.app.Application

// Wumii: installs the crash catcher as soon as the app process starts, also
// when it was started in the background (for example by a push message).
class WumiiApplication : Application() {
    override fun onCreate() {
        super.onCreate()
        MainActivity.installCrashCatcher(this)
    }
}
