package com.seniorcourse;

import io.github.cdimascio.dotenv.Dotenv;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;

import java.util.TimeZone;

@SpringBootApplication
public class SeniorCourseApplication {

    public static void main(String[] args) {
        TimeZone.setDefault(TimeZone.getTimeZone("UTC"));
        loadDotenv();
        SpringApplication.run(SeniorCourseApplication.class, args);
    }

    private static void loadDotenv() {
        Dotenv dotenv = Dotenv.configure()
                .ignoreIfMissing()
                .ignoreIfMalformed()
                .load();

        dotenv.entries().forEach(entry -> {
            String key = entry.getKey();
            String value = entry.getValue();
            if (System.getenv(key) == null && System.getProperty(key) == null && value != null) {
                System.setProperty(key, value);
            }
        });

        String dbSsl = System.getenv("DB_SSL");
        if (dbSsl == null) {
            dbSsl = System.getProperty("DB_SSL", "true");
        }
        String sslMode = "false".equalsIgnoreCase(dbSsl.trim()) ? "DISABLED" : "PREFERRED";
        if (System.getProperty("DB_SSL_MODE") == null) {
            System.setProperty("DB_SSL_MODE", sslMode);
        }
    }
}
