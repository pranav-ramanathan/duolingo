import com.android.prefs.AndroidLocationsSingleton;
import com.android.resources.Density;
import com.android.sdklib.devices.ButtonType;
import com.android.sdklib.devices.Device;
import com.android.sdklib.devices.DeviceManager;
import com.android.sdklib.devices.DeviceParser;
import com.android.sdklib.devices.DeviceWriter;
import com.android.utils.StdLogger;
import java.io.ByteArrayOutputStream;
import java.nio.file.Files;
import java.nio.file.LinkOption;
import java.nio.file.Path;
import java.nio.file.StandardOpenOption;
import java.util.List;
import java.util.Properties;

// Run with the Android SDK's avdmanager classpath. No emulator or adb calls.
class GalaxyS24 {
    static final String NAME = "Duolingo_Galaxy_S24";
    static final String PROFILE = "duolingo_galaxy_s24";
    static final String IMAGE = "system-images;android-36;google_apis_playstore;arm64-v8a";

    static void require(boolean ok, String message) {
        if (!ok) throw new IllegalStateException(message);
    }

    static Device makeProfile(DeviceManager manager) {
        var builder = new Device.Builder(manager.getDevice("medium_phone", "Generic"));
        builder.setId(PROFILE);
        builder.setName("Duolingo Galaxy S24");
        builder.setManufacturer("Samsung");
        var device = builder.build();
        for (var state : device.getAllStates()) {
            var hw = state.getHardware();
            hw.setButtonType(ButtonType.SOFT);
            hw.setSkinFile(null);
            hw.setCpu("ARM64 emulator");
            hw.setGpu("Emulated");
            var panel = hw.getScreen();
            panel.setXDimension(1080);
            panel.setYDimension(2340);
            panel.setDiagonalLength(6.2);
            panel.setXdpi(Math.hypot(1080, 2340) / 6.2);
            panel.setYdpi(panel.getXdpi());
            panel.setPixelDensity(Density.XXHIGH);
        }
        return device;
    }

    static Properties read(Path path) throws Exception {
        var props = new Properties();
        try (var reader = Files.newBufferedReader(path)) { props.load(reader); }
        return props;
    }

    static void expect(Properties props, String key, String value) {
        require(value.equals(props.getProperty(key)), key + " expected " + value
                + ", found " + props.getProperty(key));
    }

    public static void main(String[] args) throws Exception {
        require(args.length == 1 && List.of("create", "check").contains(args[0]),
                "Expected create or check");
        boolean create = args[0].equals("create");
        var sdk = Path.of(System.getenv("ANDROID_HOME"));
        var tool = sdk.resolve("cmdline-tools/latest/bin/avdmanager");
        var image = IMAGE.replace(';', '/');
        require(Files.isExecutable(tool) && Files.isRegularFile(sdk.resolve(image + "/system.img")),
                "Install Android command-line tools and " + IMAGE + " before provisioning");
        var locations = AndroidLocationsSingleton.INSTANCE;
        var registry = locations.getPrefsLocation().resolve("devices.xml");
        var ini = locations.getAvdLocation().resolve(NAME + ".ini");
        var avd = ini.resolveSibling(NAME + ".avd");
        if (create) {
            for (var path : List.of(ini, avd))
                require(Files.notExists(path, LinkOption.NOFOLLOW_LINKS), "Refusing to replace " + path);
        }

        if (create && Files.notExists(registry, LinkOption.NOFOLLOW_LINKS)) {
            var manager = DeviceManager.createInstance(locations, sdk, new StdLogger(StdLogger.Level.WARNING));
            var xml = new ByteArrayOutputStream();
            DeviceWriter.writeToXml(xml, List.of(makeProfile(manager)));
            Files.write(registry, xml.toByteArray(), StandardOpenOption.CREATE_NEW);
        }
        // Validate the saved profile before giving its ID to avdmanager.
        var profile = DeviceParser.parse(registry).values().stream()
                .filter(device -> PROFILE.equals(device.getId()) && "Samsung".equals(device.getManufacturer()))
                .findFirst().orElseThrow(() -> new IllegalStateException(
                        "Missing " + PROFILE + ". Refusing to modify an existing " + registry));
        var hw = profile.getDefaultHardware();
        var panel = hw.getScreen();
        require(panel.getXDimension() == 1080 && panel.getYDimension() == 2340
                && panel.getDiagonalLength() == 6.2 && panel.getPixelDensity() == Density.XXHIGH
                && hw.getButtonType() == ButtonType.SOFT, "Unexpected SDK device profile");
        if (create) {
            var command = new ProcessBuilder(tool.toString(), "create", "avd",
                    "--name", NAME, "--package", IMAGE, "--device", PROFILE);
            var process = command.redirectOutput(ProcessBuilder.Redirect.INHERIT)
                    .redirectError(ProcessBuilder.Redirect.INHERIT).start();
            process.getOutputStream().close();
            require(process.waitFor() == 0, "avdmanager failed");
        }

        var entry = read(ini);
        expect(entry, "path", avd.toString());
        expect(entry, "target", "android-36");
        var config = read(avd.resolve("config.ini"));
        expect(config, "hw.device.name", PROFILE);
        expect(config, "hw.device.manufacturer", "Samsung");
        expect(config, "hw.initialOrientation", "portrait");
        expect(config, "hw.lcd.width", "1080");
        expect(config, "hw.lcd.height", "2340");
        expect(config, "hw.lcd.density", "480");
        expect(config, "hw.mainKeys", "no");
        expect(config, "hw.keyboard", "no");
        expect(config, "abi.type", "arm64-v8a");
        expect(config, "tag.id", "google_apis_playstore");
        expect(config, "image.sysdir.1", image + "/");
        System.out.println(NAME + " verified offline: 6.2 in, 1080x2340, 480 dpi, soft keys, " + IMAGE);
    }
}
