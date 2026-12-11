import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.ArrayList;
import java.util.List;
import java.util.stream.Stream;

import unluac.Configuration;
import unluac.Main;

/** Calls the pinned unluac library in one JVM instead of one JVM per module. */
class BatchDecompile {
    public static void main(String[] args) throws IOException {
        Path source = Path.of(args[0]);
        Path output = Files.createDirectories(Path.of(args[1]));
        Configuration config = new Configuration();
        config.opmap = args[2];
        List<String> failures = new ArrayList<>();
        int count = 0;
        try (Stream<Path> files = Files.list(source)) {
            for (Path input : files.filter(path -> path.toString().endsWith(".lua")).sorted().toList()) {
                Path target = output.resolve(input.getFileName());
                try {
                    Main.decompile(input.toString(), target.toString(), config);
                } catch (RuntimeException | IOException error) {
                    Files.deleteIfExists(target);
                    failures.add(input.getFileName() + "\t" + error);
                }
                if (++count % 1000 == 0) {
                    System.out.println("Lua modules processed: " + count);
                }
            }
        }
        Files.write(Path.of(args[3]), failures, StandardCharsets.UTF_8);
    }
}
