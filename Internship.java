
import java.time.LocalDate;
import java.util.List;

public class Internship {
    private String title;
    private String organization;
    private String location;
    private String workMode;
    private String duration;
    private List<String> requiredSkills;
    private LocalDate deadline;
    private String description;
    private String applicationLink;

    public Internship(String title, String organization,
                    String location, String workMode,
                    String duration, List<String> requiredSkills,
                    LocalDate deadline, String description,
                    String applicationLink) {

        this.title = title;
        this.organization = organization;
        this.location = location;
        this.workMode = workMode;
        this.duration = duration;
        this.requiredSkills = requiredSkills;
        this.deadline = deadline;
        this.description = description;
        this.applicationLink = applicationLink;
    }

    public String getTitle() {
        return title;
    }

    public String getOrganization() {
        return organization;
    }

    public String getLocation() {
        return location;
    }

    public String getWorkMode() {
        return workMode;
    }

    public String getDuration() {
        return duration;
    }

    public List<String> getRequiredSkills() {
        return requiredSkills;
    }

    public LocalDate getDeadline() {
        return deadline;
    }

    public String getDescription() {
        return description;
    }

    public String getApplicationLink() {
        return applicationLink;
    }

    @Override
    public String toString() {
        return "Internship Title: " + title
                + "\nOrganization: " + organization
                + "\nLocation: " + location
                + "\nWork Mode: " + workMode
                + "\nDuration: " + duration
                + "\nRequired Skills: " + requiredSkills
                + "\nDeadline: " + deadline
                + "\nDescription: " + description
                + "\nApplication Link: " + applicationLink;
    }
}
