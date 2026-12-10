
import java.util.List;

public class Student {
    private String name;
    private String email;
    private String branch;
    private List<String> skills;

    public Student(String name, String email, String branch, List<String> skills) {
        this.name = name;
        this.email = email;
        this.branch = branch;
        this.skills = skills;
    }

    public String getName() {
        return name;
    }

    public String getEmail() {
        return email;
    }

    public String getBranch() {
        return branch;
    }

    public List<String> getSkills() {
        return skills;
    }
}
